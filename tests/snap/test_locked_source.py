# SPDX-License-Identifier: Apache-2.0

"""Exercise locked source pulls against local Git remotes, without Nix/network."""

from contextlib import chdir
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[2]
LOCKED_INPUT = ROOT / "scripts/parse-flake-lock"
HELPER = ROOT / "scripts/pull-flake-source"
VERSIONS = ROOT / "scripts/compute-versions"
SYNC = 'rsync -a --checksum --delete --exclude="/target/" "$CRAFT_PART_SRC/" "$CRAFT_PART_BUILD/"'


class SourceFixture(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.project = self.root / "project"
        self.project.mkdir()
        self.source = self.project / "parts/openshell/src"
        self.build = self.source.parent / "build"
        self.source.mkdir(parents=True)
        self.remote = self.root / "upstream"
        self.remote.mkdir()
        self.env = {
            **os.environ,
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": str(self.root / "gitconfig"),
            "GIT_AUTHOR_NAME": "Test",
            "GIT_AUTHOR_EMAIL": "test@example.invalid",
            "GIT_COMMITTER_NAME": "Test",
            "GIT_COMMITTER_EMAIL": "test@example.invalid",
            "CRAFT_PROJECT_DIR": str(self.project),
            "CRAFT_PART_SRC": str(self.source),
            "CRAFT_PART_BUILD": str(self.build),
        }
        # Production still constructs HTTPS GitHub URLs; only these tests
        # redirect that exact repository to a disposable local remote.
        subprocess.run(
            ["git", "config", "--global", f"url.{self.remote.as_uri()}.insteadOf",
             "https://github.com/example/upstream.git"],
            env=self.env, check=True,
        )
        self.git(self.remote, "init", "--quiet")
        self.git(self.remote, "symbolic-ref", "HEAD", "refs/heads/main")
        (self.remote / "removed.txt").write_text("old source\n")
        (self.remote / "changed.txt").write_text("old content\n")
        (self.remote / "old-directory").mkdir()
        (self.remote / "old-directory/nested.txt").write_text("renamed source\n")
        self.first = self.commit("Initial release")
        self.git(self.remote, "tag", "v0.1.9")
        (self.remote / "removed.txt").unlink()
        (self.remote / "old-directory").rename(self.remote / "new-directory")
        (self.remote / "changed.txt").write_text("new content\n")
        (self.remote / "added.txt").write_text("new source\n")
        self.second = self.commit("Development commit")
        self.write_lock(self.second)

    def git(self, directory, *args):
        return subprocess.check_output(
            ["git", "-C", str(directory), *args], env=self.env,
            text=True, stderr=subprocess.PIPE,
        ).strip()

    def commit(self, message):
        self.git(self.remote, "add", "--all")
        self.git(self.remote, "commit", "--quiet", "-m", message)
        return self.git(self.remote, "rev-parse", "HEAD")

    def write_lock(self, revision):
        # Deliberately use nonstandard root/node labels and a moving branch
        # whose HEAD can differ from the actual locked commit.
        self.lock = {
            "version": 7,
            "root": "packaging",
            "nodes": {
                "packaging": {
                    "inputs": {"openshell": "core-pin", "desktop": "core-pin"}
                },
                "core-pin": {
                    "locked": {
                        "type": "github", "owner": "example", "repo": "upstream",
                        "rev": revision, "narHash": "sha256-not-an-archive-checksum",
                    },
                    "original": {"ref": "main"},
                },
            },
        }
        self.save_lock()

    def save_lock(self):
        (self.project / "flake.lock").write_text(json.dumps(self.lock))

    def helper(self, name, *args, check=True):
        return subprocess.run(
            [str(HELPER), name, str(self.project / "flake.lock"), str(self.source), *args], env=self.env,
            cwd=self.source, text=True, capture_output=True, check=check,
        )


class LockedInputTests(SourceFixture):
    def test_callable_from_any_working_directory(self):
        expected = self.lock["nodes"]["core-pin"]
        for directory in (self.project, ROOT, LOCKED_INPUT.parent):
            with self.subTest(directory=directory):
                result = subprocess.run(
                    [str(LOCKED_INPUT), "openshell", "json", str(self.project / "flake.lock")], env=self.env,
                    cwd=directory, text=True, capture_output=True, check=True,
                )
                self.assertEqual(json.loads(result.stdout), expected)
                self.assertEqual(result.stderr, "")

    def test_ignores_additional_lock_metadata(self):
        pin = self.lock["nodes"]["core-pin"]["locked"]
        pin.update(revCount=2, extraMetadata="irrelevant to the Git checkout")
        self.save_lock()
        result = subprocess.run(
            [str(LOCKED_INPUT), "openshell", "json", str(self.project / "flake.lock")], env=self.env,
            text=True, capture_output=True, check=True,
        )
        self.assertEqual(json.loads(result.stdout)["locked"], pin)

    def test_reads_revisions_from_stdin(self):
        for field, expected in (("locked", self.second), ("original", "main")):
            with self.subTest(field=field):
                result = subprocess.run(
                    [str(LOCKED_INPUT), "openshell", field],
                    input=json.dumps(self.lock), text=True, capture_output=True, check=True,
                )
                self.assertEqual(result.stdout.strip(), expected)

    def test_original_prefers_requested_revision_before_locked_revision(self):
        original = self.lock["nodes"]["core-pin"]["original"]
        original.clear()
        for requested, expected in ((self.first, self.first), (None, self.second)):
            with self.subTest(requested=requested):
                if requested is None:
                    original.clear()
                else:
                    original["rev"] = requested
                self.save_lock()
                result = subprocess.run(
                    [str(LOCKED_INPUT), "openshell", "original", str(self.project / "flake.lock")],
                    text=True, capture_output=True, check=True,
                )
                self.assertEqual(result.stdout.strip(), expected)

    def test_parser_is_not_specific_to_github(self):
        self.lock["nodes"]["core-pin"]["locked"]["type"] = "git"
        self.save_lock()
        result = subprocess.run(
            [str(LOCKED_INPUT), "openshell", "locked", str(self.project / "flake.lock")],
            text=True, capture_output=True, check=True,
        )
        self.assertEqual(result.stdout.strip(), self.second)

    def test_rejects_unknown_fields_and_bad_argument_counts(self):
        for args in ([], ["openshell"], ["openshell", "typo"],
                     ["openshell", "json", "flake.lock", "extra"]):
            with self.subTest(args=args):
                result = subprocess.run(
                    [str(LOCKED_INPUT), *args], text=True, capture_output=True,
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")


class LockedSourceTests(SourceFixture):
    def test_pulls_exact_locked_revision_not_branch_head(self):
        self.write_lock(self.first)
        self.helper("openshell")
        self.assertEqual(self.git(self.source, "rev-parse", "HEAD"), self.first)
        self.assertEqual(
            self.git(self.source, "rev-parse", "--is-shallow-repository"), "false"
        )
        self.assertEqual(self.git(self.source, "tag", "--points-at", "HEAD"), "v0.1.9")

    def test_history_includes_tags_and_correct_commit_distance(self):
        self.helper("openshell")
        self.assertEqual(self.git(self.source, "tag", "--merged", "HEAD"), "v0.1.9")
        self.assertEqual(
            self.git(self.source, "rev-list", "v0.1.9..HEAD", "--count"), "1"
        )

    def test_desktop_is_shallow_without_tags(self):
        self.helper("desktop", "--shallow")
        self.assertEqual(self.git(self.source, "rev-parse", "HEAD"), self.second)
        self.assertEqual(
            self.git(self.source, "rev-parse", "--is-shallow-repository"), "true"
        )
        self.assertEqual(self.git(self.source, "tag"), "")

    def test_history_can_be_fetched_after_a_shallow_pull(self):
        self.helper("openshell", "--shallow")
        self.assertEqual(
            self.git(self.source, "rev-parse", "--is-shallow-repository"), "true"
        )
        self.helper("openshell")
        self.assertEqual(
            self.git(self.source, "rev-parse", "--is-shallow-repository"), "false"
        )
        self.assertEqual(
            self.git(self.source, "rev-list", "v0.1.9..HEAD", "--count"), "1"
        )

    def test_lockfile_only_change_repulls_and_removes_stale_files(self):
        self.write_lock(self.first)
        self.helper("openshell")
        shutil.copytree(self.source, self.build)
        (self.build / "target").mkdir()
        (self.build / "target/cache").write_text("preserve compiled dependencies")
        (self.source / "untracked").write_text("old generated file")

        self.write_lock(self.second)
        self.helper("openshell")
        self.assertFalse((self.source / "removed.txt").exists())
        self.assertFalse((self.source / "old-directory").exists())
        self.assertTrue((self.source / "new-directory/nested.txt").exists())
        self.assertFalse((self.source / "untracked").exists())
        self.assertEqual((self.source / "changed.txt").read_text(), "new content\n")
        # Craft Parts overlays updated source files onto the old build tree.
        def copy(src, dst):
            # Like Craft Parts, unlink existing files before copying read-only
            # Git objects (a plain copytree overlay cannot overwrite those).
            Path(dst).unlink(missing_ok=True)
            return shutil.copy2(src, dst)

        shutil.copytree(self.source, self.build, dirs_exist_ok=True, copy_function=copy)
        subprocess.run(["bash", "-ec", SYNC], env=self.env, check=True)
        self.assertFalse((self.build / "removed.txt").exists())
        self.assertFalse((self.build / "old-directory").exists())
        self.assertTrue((self.build / "new-directory/nested.txt").exists())
        self.assertTrue((self.build / "added.txt").exists())
        self.assertTrue((self.build / "target/cache").exists())
        self.assertEqual(self.git(self.build, "rev-parse", "HEAD"), self.second)

    def test_repull_drops_obsolete_tags(self):
        self.helper("openshell")
        self.git(self.remote, "tag", "--delete", "v0.1.9")
        self.git(self.remote, "tag", "v0.1.10", self.first)
        self.helper("openshell")
        self.assertEqual(self.git(self.source, "tag"), "v0.1.10")

    def test_repull_updates_moved_tags(self):
        self.helper("openshell")
        self.git(self.remote, "tag", "--force", "v0.1.9", self.second)
        self.helper("openshell")
        self.assertEqual(
            self.git(self.source, "rev-parse", "refs/tags/v0.1.9^{commit}"), self.second
        )

    def test_repull_discards_packaging_changes_and_ignored_generated_files(self):
        self.helper("openshell")
        (self.source / "changed.txt").write_text("packaging stamp\n")
        (self.source / ".git/info/exclude").write_text("generated/\n")
        (self.source / "generated").mkdir()
        (self.source / "generated/output").write_text("old generated source\n")
        self.helper("openshell")
        self.assertEqual((self.source / "changed.txt").read_text(), "new content\n")
        self.assertFalse((self.source / "generated").exists())

    def test_failed_fetch_preserves_previous_source(self):
        self.helper("openshell")
        (self.source / "changed.txt").write_text("existing packaging stamp\n")
        (self.source / "untracked").write_text("existing generated source\n")
        self.write_lock("0" * 40)
        result = self.helper("openshell", check=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.git(self.source, "rev-parse", "HEAD"), self.second)
        self.assertEqual(
            (self.source / "changed.txt").read_text(), "existing packaging stamp\n"
        )
        self.assertTrue((self.source / "untracked").exists())

    def test_build_sync_checks_contents_when_size_and_timestamp_match(self):
        source = self.source / "same.txt"
        self.build.mkdir()
        destination = self.build / "same.txt"
        source.write_text("new content\n")
        destination.write_text("old content\n")
        stamp = source.stat()
        os.utime(destination, ns=(stamp.st_atime_ns, stamp.st_mtime_ns))
        subprocess.run(["bash", "-ec", SYNC], env=self.env, check=True)
        self.assertEqual(destination.read_text(), "new content\n")

    def test_rejects_bad_inputs_before_replacing_source(self):
        for field, value in (("type", "git"), ("rev", "abc123"), ("repo", "../other"),
                             ("owner", "--upload-pack=bad"), ("dir", "subdirectory"),
                             ("host", "example.invalid"), ("submodules", True),
                             ("lfs", True)):
            with self.subTest(field=field):
                self.write_lock(self.second)
                self.lock["nodes"]["core-pin"]["locked"][field] = value
                self.save_lock()
                result = self.helper("openshell", check=False)
                self.assertNotEqual(result.returncode, 0)
                self.assertIn("pull-flake-source:", result.stderr)
                self.assertEqual(list(self.source.iterdir()), [])

    def test_rejects_missing_input_follows_and_unknown_lock_version(self):
        self.assertNotEqual(self.helper("missing", check=False).returncode, 0)
        self.lock["nodes"]["packaging"]["inputs"]["openshell"] = ["desktop"]
        self.save_lock()
        self.assertNotEqual(self.helper("openshell", check=False).returncode, 0)
        self.lock["version"] = 99
        self.save_lock()
        self.assertIn(
            "parse-flake-lock:",
            self.helper("openshell", check=False).stderr,
        )

    def test_refuses_to_replace_packaging_checkout(self):
        self.source = self.project
        self.assertNotEqual(self.helper("openshell", check=False).returncode, 0)
        self.assertTrue((self.project / "flake.lock").exists())

    def test_arbitrary_destination_without_craft_environment(self):
        destination = self.root / "checkout with spaces"
        environment = {key: value for key, value in self.env.items() if not key.startswith("CRAFT_")}
        subprocess.run(
            [str(HELPER), "openshell", str(self.project / "flake.lock"), str(destination)],
            env=environment, cwd=ROOT, capture_output=True, check=True,
        )
        self.assertEqual(self.git(destination, "rev-parse", "HEAD"), self.second)

    def test_craft_parts_incremental_build(self):
        try:
            import craft_parts
        except ImportError:
            self.skipTest("optional lifecycle integration test requires craft-parts")

        definition = {
            "parts": {
                "openshell": {
                    "plugin": "nil",
                    "source": ".",
                    "source-type": "local",
                    "override-pull": (
                        f'"{HELPER}" openshell "$CRAFT_PROJECT_DIR/flake.lock" "$CRAFT_PART_SRC"\n'
                        'version=$(git rev-parse --short HEAD)\n'
                        'if [ "$(craftctl get version)" != "$version" ]; then\n'
                        '  craftctl set version="$version"\n'
                        'fi'
                    ),
                    "override-build": (
                        SYNC + '\n'
                        'mkdir -p "$CRAFT_PART_INSTALL/bin"\n'
                        'cp changed.txt "$CRAFT_PART_INSTALL/bin/content"'
                    ),
                },
                "consumer": {"plugin": "nil", "after": ["openshell"]},
            },
        }

        def build():
            manager = craft_parts.LifecycleManager(
                definition,
                application_name="test",
                work_dir=self.project,
                cache_dir=self.root / "cache",
                ignore_local_sources=["parts", "stage", "prime"],
                ignore_outdated=["parts", "stage", "prime"],
                project_vars=craft_parts.ProjectVarInfo.unmarshal({
                    "version": craft_parts.ProjectVar(
                        value="", part_name="openshell"
                    ).marshal(),
                }),
            )
            actions = manager.plan(craft_parts.Step.STAGE)
            with manager.action_executor() as executor:
                executor.execute(actions)
            return actions

        with patch.dict(os.environ, self.env), chdir(self.project):
            self.write_lock(self.first)
            build()
            self.assertTrue((self.build / "removed.txt").exists())
            unchanged = build()
            self.assertTrue(all(
                action.action_type == craft_parts.ActionType.SKIP
                for action in unchanged
            ))
            self.write_lock(self.second)
            # A changed pull script and local source, with a dependent part,
            # can schedule both a repull and a source update in one invocation.
            definition["parts"]["openshell"]["override-pull"] += "\n# Updated recipe\n"
            actions = build()
            self.assertGreaterEqual(sum(
                action.part_name == "openshell"
                and action.step == craft_parts.Step.PULL
                and action.action_type != craft_parts.ActionType.SKIP
                for action in actions
            ), 2)
            self.assertTrue(any(
                action.step == craft_parts.Step.PULL
                and action.action_type == craft_parts.ActionType.UPDATE
                for action in actions
            ))
            self.assertFalse((self.build / "removed.txt").exists())
            self.assertFalse((self.build / "old-directory").exists())
            self.assertTrue((self.build / "new-directory/nested.txt").exists())
            self.assertEqual(
                (self.project / "stage/bin/content").read_text(), "new content\n"
            )


class SourceVersionsTests(SourceFixture):
    def setUp(self):
        super().setUp()
        # A stand-in tests delegation and arguments without duplicating upstream's
        # version algorithm or requiring network access to obtain its script.
        script = self.remote / "tasks/scripts/release.py"
        script.parent.mkdir(parents=True)
        self.fallback = {
            "python": "0.1.10.dev2+gabcdef123",
            "snap": "0.1.10-dev.2-gabcdef123",
            "cargo": "0.1.10-dev.2+gabcdef123",
            "docker": "0.1.10-dev.2-gabcdef123",
            "npm": "0.1.10-dev.2.gabcdef123",
            "deb": "0.1.10~dev.2+gabcdef123-1",
            "rpm_version": "0.1.10", "rpm_release": "0.dev.2.gabcdef123",
            "git_tag": "v0.1.9", "git_sha": "abcdef123", "git_distance": 2,
        }
        script.write_text(
            "import json, sys\n"
            "from pathlib import Path\n"
            "assert sys.argv[1:] == ['get-version', '--json']\n"
            "Path(__file__).resolve().parents[2].joinpath('upstream-called').touch()\n"
            f"print(json.dumps({self.fallback!r}))\n"
        )
        self.revision = self.commit("Version script fixture")
        self.write_lock(self.revision)

    def version_command(self):
        return [str(VERSIONS), str(self.project / "flake.lock"),
                str(self.source / "tasks/scripts/release.py")]

    def versions(self, ref=None, check=True):
        self.lock["nodes"]["core-pin"]["original"] = (
            {} if ref is None else {"ref": ref}
        )
        self.save_lock()
        self.helper("openshell")
        return subprocess.run(
            self.version_command(), env=self.env, cwd=self.source,
            text=True, capture_output=True, check=check,
        )

    def assert_preferred(self, ref, expected):
        result = self.versions(ref)
        base, _, pre = expected.partition("-pre.")
        self.assertEqual(
            json.loads(result.stdout),
            {
                "python": base + "rc" + pre if pre else base,
                "snap": expected, "cargo": expected, "docker": expected, "npm": expected,
                "deb": base + ("~pre." + pre if pre else "") + "-1",
                "rpm_version": base, "rpm_release": "0.pre." + pre if pre else "1",
                "git_tag": ref, "git_sha": self.git(self.source, "rev-parse", "--short=9", "HEAD"),
                "git_distance": 0,
            },
        )
        self.assertEqual(result.stderr, "")
        self.assertFalse((self.source / "upstream-called").exists())

    def test_pinned_prerelease_wins_over_stable_and_higher_prerelease(self):
        for tag in ("v0.1.10", "v0.1.10-pre.2", "v0.1.10-pre.3"):
            self.git(self.remote, "tag", tag)
        self.assert_preferred("v0.1.10-pre.2", "0.1.10-pre.2")

    def test_pinned_stable_wins_over_higher_stable(self):
        for tag in ("v0.1.10", "v0.2.0"):
            self.git(self.remote, "tag", tag)
        self.assert_preferred("v0.1.10", "0.1.10")

    def test_annotated_tag_without_v_prefix(self):
        self.git(self.remote, "tag", "--annotate", "0.1.10-pre.2", "-m", "Release")
        self.assert_preferred("0.1.10-pre.2", "0.1.10-pre.2")

    def test_tag_numbers_are_formatted_like_upstream(self):
        self.git(self.remote, "tag", "v00.01.010-pre.2")
        self.assert_preferred("v00.01.010-pre.2", "0.1.10-pre.2")

    def test_missing_or_mismatched_release_tag_warns_and_delegates(self):
        self.git(self.remote, "tag", "v0.1.10", self.first)
        for ref in ("v0.1.10", "v0.1.10-pre.2"):
            with self.subTest(ref=ref):
                result = self.versions(ref)
                self.assertEqual(json.loads(result.stdout), self.fallback)
                self.assertIn("warning:", result.stderr)
                self.assertTrue((self.source / "upstream-called").exists())

    def test_branch_commit_and_unrelated_tag_delegate_without_dev_flag(self):
        self.git(self.remote, "tag", "dev")
        # A release-shaped branch is not mistaken for a tag.
        self.git(self.remote, "branch", "v0.1.10")
        for ref in ("main", None, "dev", "v0.1.10"):
            with self.subTest(ref=ref):
                result = self.versions(ref)
                self.assertEqual(json.loads(result.stdout), self.fallback)
                self.assertTrue((self.source / "upstream-called").exists())
                if ref != "v0.1.10":
                    self.assertEqual(result.stderr, "")

    def test_refuses_a_checkout_that_does_not_match_the_lock(self):
        self.versions()
        self.lock["nodes"]["core-pin"]["locked"]["rev"] = self.first
        self.save_lock()
        result = subprocess.run(
            self.version_command(), env=self.env, cwd=self.source,
            text=True, capture_output=True,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("checkout does not match", result.stderr)

    def test_upstream_script_failure_propagates(self):
        self.versions()
        (self.source / "tasks/scripts/release.py").write_text("raise SystemExit(42)\n")
        result = subprocess.run(
            self.version_command(), env=self.env, cwd=self.source,
            text=True, capture_output=True,
        )
        self.assertNotEqual(result.returncode, 0)

    def test_version_computation_does_not_impose_a_snap_length_limit(self):
        tag = "v0.1." + "1" * 30
        self.git(self.remote, "tag", tag)
        result = self.versions(tag)
        self.assertEqual(json.loads(result.stdout)["rpm_version"], tag[1:])

    def test_explicit_relative_paths_from_outside_checkout_without_craft(self):
        self.versions()
        environment = {key: value for key, value in self.env.items() if not key.startswith("CRAFT_")}
        result = subprocess.run(
            [str(VERSIONS), "project/flake.lock",
             "project/parts/openshell/src/tasks/scripts/release.py"],
            env=environment, cwd=self.root, text=True, capture_output=True, check=True,
        )
        self.assertEqual(json.loads(result.stdout), self.fallback)

    def test_supplied_script_path_is_used(self):
        self.versions()
        alternate = self.source / "other/scripts/release.py"
        alternate.parent.mkdir(parents=True)
        (self.source / "tasks/scripts/release.py").rename(alternate)
        result = subprocess.run(
            [str(VERSIONS), str(self.project / "flake.lock"), str(alternate)],
            env=self.env, cwd=ROOT, text=True, capture_output=True, check=True,
        )
        self.assertEqual(json.loads(result.stdout), self.fallback)


if __name__ == "__main__":
    unittest.main()
