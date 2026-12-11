<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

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

## Deb

`deb/` holds the Debian packaging of `openshelld`, the OpenShell gateway with
the Docker and Podman compute drivers built in. Nix assembles the source tree
with the pinned `desktop` source, and `dpkg-buildpackage` builds it in a
Debian 13 container, so this needs Docker. The package is written to
`artifacts/`, or to the directory given as an argument:

```sh
nix run .#deb
```

The package is named `openshell`. It installs `openshelld` and a systemd user
unit, started with `systemctl --user enable --now openshelld`.

## Integration tests

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```

Install the Debian package, read from `artifacts/openshell.deb`, on Ubuntu with
Docker and run a command in a sandbox:

```sh
nix run .#tmachine -- test ubuntu-docker deb smoke
```
