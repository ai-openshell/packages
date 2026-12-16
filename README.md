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

The `openshell` Debian package includes the `openshell` CLI and the
`openshelld` gateway with the Docker and Podman drivers built in. Nix
assembles both source trees from the Desktop pin. The build runs
`dpkg-buildpackage` in a Debian 13 container and requires Docker.
It writes the package to `artifacts/` or to the directory given as an argument.

```sh
nix run .#deb
```

After installation, start the gateway as the user who will run the CLI.

```sh
systemctl --user enable --now openshelld
openshell status
```

The package sets the local gateway at `https://127.0.0.1:17670` as the
system default in `/etc/openshell`. Each user's gateway selection takes
precedence. Client certificates stay in the user's configuration directory.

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
