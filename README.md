<!-- SPDX-License-Identifier: Apache-2.0 -->

# OpenShell packages

The OpenShell Debian package installs the `openshell` CLI and the
`openshelld` gateway. You can run sandboxes locally with Docker, Podman
or microVMs.

## Install OpenShell

On amd64 and arm64 Linux systems with APT, Bash and curl, the installer
uses `dpkg` to select the package for your architecture.
Run this command **as root** to install the latest stable release.

```sh
curl -fsSL https://raw.githubusercontent.com/ai-openshell/packages/main/install.sh | bash
```

If the GitHub CLI (`gh`) is installed, the installer checks the package's
SHA-256 digest against GitHub before running APT. Make sure `gh` is
authenticated as root. If the check fails, installation stops. Without
`gh`, the installer skips this check.

If you're upgrading from `openshell-gateway`, follow the
[migration instructions](#upgrading-from-openshell-gateway) after installation.

### Choose a version

To try the latest prerelease, set `CHANNEL=pre`. Each new prerelease
replaces the previous one.

```sh
curl -fsSL https://raw.githubusercontent.com/ai-openshell/packages/main/install.sh | CHANNEL=pre bash
```

To install a specific stable version, choose a tag from
[GitHub Releases](https://github.com/ai-openshell/packages/releases) and
omit the leading `v`. For example, for tag `v0.1.14` run the following command.

```sh
curl -fsSL https://raw.githubusercontent.com/ai-openshell/packages/main/install.sh | VERSION=0.1.14 bash
```

`VERSION` takes precedence over `CHANNEL`. Leave both unset for the latest
stable release.

## Start the local gateway

Return to your **regular user session**. On first use, start the systemd
user service, register the gateway and check that the CLI can reach it.

```sh
systemctl --user enable --now openshelld
openshell gateway add https://127.0.0.1:17670 --local --name openshell
openshell status
```

## Configure the sandbox driver

The gateway selects a driver automatically. The package provides the
Docker, Podman and VM sandbox paths and the VM kernel path in
`/etc/openshell/gateway.toml`. To override these defaults, add files under
`~/.config/openshell/gateway.d/*.toml`.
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

## Upgrading from openshell-gateway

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

## Development

### Build the Debian package

The build requires Nix and Docker. Run the following command from the
repository root to write the package to `artifacts/`.

```sh
nix run .#deb
```

To choose another output directory, use `nix run .#deb -- <directory>`.
Nix assembles the Desktop and OpenShell sources and fetches the guest
kernel, sandbox and supervisor from pinned Quay layers. The build runs
`dpkg-buildpackage` in a Debian 13 container. All three drivers share the
installed sandbox executable. The VM driver embeds the supervisor and
static `umoci`.

### Update the sources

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

### Runtime artifacts

On Linux, `nix build '.#openshell-runtime-artifacts^*'` builds both outputs.
The default output contains the sandbox executable for all three drivers
and the VM kernel. The `embed` output contains the compressed supervisor
and static `umoci` that Cargo embeds in the VM driver.
The Debian build uses both outputs directly.

### Formatting

Format the repository and run the flake checks.

```sh
nix fmt
nix flake check
```

### Integration tests

The integration tests require Linux with KVM. To check that the test
guests boot, run the Ubuntu and Fedora boot tests.

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```

Each command below installs `artifacts/openshell.deb` in a separate Ubuntu guest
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
