<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the Desktop
release tag in `flake.nix` and run the following commands.

```sh
nix flake update desktop
nix run .#update-runtime-artifacts
```

The updater resolves Quay's sandbox and supervisor images by OpenShell
release tag and the kernel by its Linux LTS version. Commit the resulting
layer digests in `openshell-runtime-artifacts/pins.json` with `flake.lock`.
The updater runs from any directory in this checkout on Linux and on
Apple silicon Macs.

## Runtime artifacts

On Linux, `nix build '.#openshell-runtime-artifacts^*'` builds both outputs.
The default output contains the sandbox executable for all three drivers
and the VM kernel. The `embed` output contains the compressed supervisor
and static `umoci` that Cargo embeds in the VM driver.
The Debian build uses both outputs directly.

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
kernel, sandbox and supervisor from pinned Quay layers. The drivers share
the installed sandbox executable. The VM driver embeds the supervisor and
static `umoci`. The build runs
`dpkg-buildpackage` in a Debian 13 container and requires Docker.
It writes the package to `artifacts/` or to the directory given as an argument.

```sh
nix run .#deb
```

The user service reads `/etc/openshell/gateway.toml` for the Docker, Podman
and VM sandbox paths and the VM kernel path. It auto-detects the driver.
To override these defaults, use `~/.config/openshell/gateway.d/*.toml`.
The service reads these files in lexical order instead of loading a user
`gateway.toml`. Each file must declare `[openshell]` with `version = 2`.

To select microVMs, make sure your user can read and write `/dev/kvm` and
create `~/.config/openshell/gateway.d/10-driver.toml` with these settings.

```toml
[openshell]
version = 2

[openshell.gateway]
compute_driver = "vm"
```

Restart a running gateway with `systemctl --user restart openshelld` after
changing the configuration.

For any driver, start the user service and register the local gateway once
as the user who will run the CLI.

```sh
systemctl --user enable --now openshelld
openshell gateway add https://127.0.0.1:17670 --local --name openshell
```

### Upgrading from openshell-gateway

If you used the old gateway, run the migration once from your own session
after upgrading the Debian package. Run it without `sudo`.

```sh
openshell-migrate
```

The command moves `~/.config/openshell/gateway.toml` to
`~/.config/openshell/gateway.d/00-gateway.toml` without overwriting an
existing file. The service still reads `~/.config/openshell/gateway.env`.
The migration preserves whether the gateway starts at login and whether
it is currently running. Switching a running gateway briefly interrupts
connections. Existing registrations, certificates and sandbox data stay
in place.

## Integration tests

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```

Each command installs `artifacts/openshell.deb` in a separate Ubuntu guest
with Docker or rootless Podman. The test runs a command in a sandbox, checks
that the selected engine runs only the workload container, then deletes the
sandbox.

```sh
nix run .#tmachine -- test ubuntu-docker deb smoke
nix run .#tmachine -- test ubuntu-podman deb smoke-podman
```

With nested KVM enabled, run a microVM in Ubuntu and check its kernel
release against the Desktop pin.

```sh
nix run .#tmachine -- test ubuntu-vm deb smoke-vm
```
