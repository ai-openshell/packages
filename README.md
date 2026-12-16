<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the commit in
`desktop.url` in `flake.nix`, then update the lock:

```sh
nix flake update desktop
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
