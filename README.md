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
`main`, or manual dispatch, then tests the same run's amd64 snap with Spread.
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

### Spread package tests

Spread runs package and driver tests in disposable image-garden VMs. It requires
Linux with KVM; VM-driver tests also require nested virtualization. Install the
spread backend first:

```sh
sudo snap install image-garden
sudo snap alias image-garden.spread spread
```

Place any package artifacts to test in the repository root, with one
matching artifact per package and architecture matching the test suites
you intend to run.

Then, run any combination of systems, suites, and tests you wish:

```sh
spread -list
# runs all tests for ubuntu 26.04
spread -v garden:ubuntu-cloud-26.04
# runs the deb test suite on all systems
spread -v garden:tests/deb/
# runs the rpm test suite on fedora 44
spread -v garden:fedora-cloud-44:tests/rpm/
# runs a particular test from the snap suite on debian 12
spread -v garden:debian-cloud-12:tests/snap/user-podman-mount
```

Run `spread -v garden` for the full applicable matrix, including Snap Store
canaries, though beware that this requires a lot of system memory, as VMs run
in parallel.

Executable helpers under `tests/lib/` provide focused commands which should be
reusable by other test frameworks. Do not run destructive fixture helpers on a
workstation or a VM containing work you want to keep.

#### Spread in CI

`.github/workflows/snap-ci.yml` coordinates builds and the reusable `spread.yml`
workflow. CI runs only `tests/snap/` and `tests/canary-snap-store/`, initially
on amd64. Once .deb and .rpm packaging are added, the `tests/deb` and `tests/rpm`
suites should be enabled in CI as well.

Systems are discovered with `spread -list` for each suite, with one system per
`openshell-hosted-amd64-8` runner, so only one VM per runner. Runners need
snapd, passwordless sudo, and working KVM.

Store canaries run only on pushes to `main`, after successful builds and local
snap tests, and install the `latest/edge` channel of the OpenShell snap directly
from the Store without local artifacts or manual interface connections. Until
publishing is implemented, they test the existing Store revision. Once snap
publishing is added to the CI, they should always run after the publishing
workflow and test the just-published snap channel.

### tmachine

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```
