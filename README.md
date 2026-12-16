<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the commit in
`desktop.url` in `flake.nix`, then update the lock:

```sh
nix flake update desktop
nix run .#update-vm-runtime
```

The updater reads the Quay manifests for Desktop's OpenShell revision and
kernel version. Commit `vm-runtime/pins.json` with `flake.lock` when it changes.

## VM runtime

Build the shared guest kernel, compressed sandbox, supervisor and static
`umoci` for the host architecture with `nix build .#vm-runtime`. The Debian
build uses this flake package directly.

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```

## Deb

The `openshell` Debian package includes the `openshell` CLI and the
`openshelld` gateway with Docker, Podman, VM and shared supervisor support.
Nix assembles both source trees from the Desktop pin and fetches the guest
kernel, sandbox and supervisor from pinned Quay layers. The VM driver embeds
the sandbox, supervisor and static `umoci`. The build runs
`dpkg-buildpackage` in a Debian 13 container and requires Docker.
It writes the package to `artifacts/` or to the directory given as an argument.

```sh
nix run .#deb
```

To use microVMs, make sure your user can read and write `/dev/kvm` and
configure `~/.config/openshell/gateway.toml` before starting the service.

```toml
[openshell]
version = 2

[openshell.gateway]
compute_driver = "vm"

[openshell.drivers.vm]
kernel_path = "/usr/lib/openshell/vm-kernel"
```

For any driver, start the user service and register the local gateway once
as the user who will run the CLI.

```sh
systemctl --user enable --now openshelld
openshell gateway add https://127.0.0.1:17670 --local --name openshell
```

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

With nested KVM enabled, run a microVM in Ubuntu and check its kernel
release against the Desktop pin.

```sh
nix run .#tmachine -- test ubuntu-vm deb smoke-vm
```
