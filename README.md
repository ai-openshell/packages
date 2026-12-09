<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Building the snap

Build from the repository root with Snapcraft and its default managed build
environment (LXD on Linux):

```sh
snapcraft pack
```

Alternatively, with Docker installed, use Canonical's core24 Snapcraft image:

```sh
./docker-snapcraft
# Optional Snapcraft pack arguments:
./docker-snapcraft --verbose
```

The helper always runs `snapcraft pack`; omit the `pack` command and pass only its
options. It copies the entire current directory from a read-only mount into one
ephemeral container, so recipes can use any repository files. It also works in CI.

The Snap CI workflow builds amd64 and arm64 packages on pull requests, pushes to
`main`, or manual dispatch, then tests the same run's amd64 snap with tmachine.
Built snaps are available as workflow artifacts. The reusable Snap workflow can
also be dispatched manually for builds only. Neither workflow publishes to the
Snap Store.

## Updating a nix source

The upstream sources are pinned as inputs in `flake.nix`. To move to a new
release, change the input's tag or revision in `flake.nix`, then update the
lock:

```sh
nix flake update openshell
nix flake update desktop
```

Changes to `flake.nix` and `flake.lock` should be committed together.

### Snap builds use nix to fetch sources

The static `snap/snapcraft.yaml` invokes Nix to fetch the exact locked
OpenShell core and desktop sources and verify their NAR hashes. Snapcraft then
copies the immutable source trees into writable directories shared by the core
and driver parts, which build them with Cargo. The source part adopts the
tagged version; both builds read it directly with `craftctl get version` and
export it as `OPENSHELL_IMAGE_TAG` to Cargo.

Nix is installed as a build-only dependency inside Snapcraft's build environment;
the host does not require Nix. Nix and its store are not included in the snap.

The OpenShell input must name a stable or `-pre.N` release reference. An inline
Nix expression reads this reference from `flake.nix` and removes its optional
leading `v`. For example, `v0.1.12-pre.5` produces `0.1.12-pre.5`, even when the
locked commit is also tagged `v0.1.12`. This single version is used for the snap,
Cargo workspace stamp, and runtime image tags consumed by both desktop drivers.
The desktop input can remain commit-pinned; it does not determine those versions.

The declared release reference labels the locked snapshot: the build does not
query live Git tags or check whether a remote tag has subsequently moved. Nix
verifies the locked source content. No Git history is fetched, and development
versions from branch or commit-only OpenShell pins are not currently supported.

When publishing is added, stable tags will select `latest/stable` and `-pre` tags
`latest/beta`. Publishing is not enabled yet.

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```

## Integration tests

Tests run in disposable tmachine VMs using Nix and KVM, with Ubuntu 24.04,
Ubuntu 26.04, and Fedora 44 guests. VM-driver tests additionally need nested KVM.
The host needs working `/dev/kvm` access for both the invoking user and Nix
builders, and `kvm` in Nix's `system-features` when building guest images locally.

Stage architecture-matching packages under these fixed names. Only the selected
installer's artifacts are required:

```sh
mkdir -p artifacts
cp openshell_0.1.11_amd64.snap artifacts/openshell.snap
# For native package tests:
cp openshell_0.1.11-1_amd64.deb artifacts/openshell.deb
cp openshell-0.1.11-1.fc44.x86_64.rpm artifacts/openshell.rpm
cp openshell-gateway-0.1.11-1.fc44.x86_64.rpm artifacts/openshell-gateway.rpm
```

Select a baseline platform and testsuite to run all of its supported runtime
variants. Each `--runtime` flag narrows the run to one variant; repeat it to select
multiple independent variants. `docker+podman` selects the tests with both
installed, while `none` selects no-runtime rejection tests. The suite selects the
OpenShell package automatically:

```sh
nix run .#tmachine -- test ubuntu-24.04 boot
nix run .#tmachine -- test ubuntu-26.04 snap
nix run .#tmachine -- test ubuntu-26.04 snap --runtime docker
# Separate Docker-only and Podman-only test VMs:
nix run .#tmachine -- test ubuntu-26.04 snap --runtime docker --runtime podman
# One VM with both runtimes installed:
nix run .#tmachine -- test ubuntu-26.04 snap --runtime docker+podman
nix run .#tmachine -- test ubuntu-26.04 snap --runtime none
nix run .#tmachine -- test ubuntu-26.04 deb --runtime podman
nix run .#tmachine -- test ubuntu-24.04 deb --runtime vm
nix run .#tmachine -- test fedora-44 rpm --runtime podman
# Fresh Store installation; no local artifacts are needed:
nix run .#tmachine -- test ubuntu-26.04 snap-store --runtime docker
```

Each package testsuite is independent. See [the test layout and coverage
table](tests/tmachine/README.md) for all supported environment combinations.

`.github/workflows/snap-ci.yml` builds amd64/arm64 snaps, then calls the reusable
`tmachine.yml` workflow to test this run's amd64 snap. Ordinary GitHub matrix
jobs run one platform/suite per runner, with its variants run sequentially.
deb/rpm tests remain local until their build pipelines exist.

Store canaries run on pushes to `main` after local snap tests. They install
`latest/edge` afresh and check automatic interface connections without manually
connecting them. Until publishing exists, they test the current Store revision.
Future publication belongs after local tests, with canaries following publication.
