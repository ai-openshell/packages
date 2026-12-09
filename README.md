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

The Snap workflow builds amd64 and arm64 packages on pull requests, pushes to
`main`, or manual dispatch. Built snaps are available as workflow artifacts;
the workflow does not publish to the Snap Store.

## Updating a Nix source

The upstream sources are pinned as inputs in `flake.nix`. To move to a new
release, change the tag in the input's `url`, then update the lock:

```sh
nix flake update openshell
```

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```

## Integration tests

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```
