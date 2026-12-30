<!-- SPDX-License-Identifier: Apache-2.0 -->

# OpenShell packages

The OpenShell Debian and RPM packages install the `openshell` CLI and the
`openshelld` gateway. You can run sandboxes locally with Docker, Podman
or microVMs.

## How this repository fits with the others

OpenShell is built from three repositories.

- [ai-openshell/openshell](https://github.com/ai-openshell/openshell) holds the
  core: the CLI, the gateway, the sandbox and supervisor runtime, the policy
  engine and the test infrastructure.
- [ai-openshell/desktop](https://github.com/ai-openshell/desktop) holds the
  Docker, Podman and VM compute drivers and `openshelld`, the gateway binary
  with those drivers linked in. It depends on core's crates through Git
  dependencies locked to one core revision.
- This repository builds the installable packages from those sources and pins
  the runtime artifacts they ship: the guest kernel, the sandbox executable
  and the supervisor.

Desktop pins core, and this repository pins Desktop. To move to a new release,
follow [Update the sources](#update-the-sources).

To report a problem or ask a question, open an issue in the repository that
owns the code, or join the [CNCF Slack](https://slack.cncf.io/) and post in
[#openshell-dev](https://cloud-native.slack.com/archives/C0B6Y8WQHU1).

This repository builds the Debian package and the RPM today. These are planned
or in progress and are not available yet:

- A snap package.
- An Apple silicon macOS install through `install.sh`, which also lets core's
  installer be retired. Until then, macOS installs use core's installer.

To contribute, see [CONTRIBUTING.md](CONTRIBUTING.md). Sign off every commit
and get an approval from a code owner.

## Install OpenShell

On Debian or Ubuntu with APT, or Fedora with DNF, run this command
**as root** to install the latest stable release. The installer requires
Bash and curl and selects the amd64 or arm64 package for your system.

```sh
curl -fsSL https://raw.githubusercontent.com/ai-openshell/packages/main/install.sh | bash
```

If the GitHub CLI (`gh`) is installed, the installer checks the package's
SHA-256 digest against GitHub before running APT or DNF. Make sure `gh` is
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

Return to your **regular user session**. If you use rootless Podman on
Fedora, enable the user socket before starting the gateway.

```sh
systemctl --user enable --now podman.socket
```

On first use, start the systemd user service, register the gateway and
check that the CLI can reach it.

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

On Fedora, auto-detection can select Podman even when its user socket
is disabled. To use Docker, make sure your user can access the Docker
socket and set `compute_driver = "docker"` in the same drop-in.

Restart a running gateway with `systemctl --user restart openshelld` after
changing the configuration.

## Upgrading from openshell-gateway

If you used the old gateway, run the migration once from your own session
after upgrading the Debian package or RPM. Run it without `sudo`.

```sh
openshell-migrate
```

The command moves `~/.config/openshell/gateway.toml` to
`~/.config/openshell/gateway.d/00-gateway.toml` without overwriting an
existing file. The service still reads `~/.config/openshell/gateway.env`.
Existing registrations, certificates and sandbox data stay in place.

On Debian, the migration preserves whether the gateway starts at login
and whether it is currently running. Switching a running gateway briefly
interrupts connections.

On Fedora, upgrading replaces the old `openshell-gateway` RPM. Its removal
stops and disables the old service. After running `openshell-migrate`,
enable the Podman user socket if you use rootless Podman, then start
the new service as your normal user.

```sh
systemctl --user enable --now openshelld
```

## Development

### Build the Debian package

The build requires Nix and Docker. Run the following command from the
repository root to write the package to `artifacts/`.

```sh
nix run .#deb
```

To choose another output directory, use `nix run .#deb -- <directory>`.
Nix assembles the Desktop source and fetches the guest kernel and sandbox
from pinned Quay layers. Cargo fetches the OpenShell commit that Desktop
pins for both the gateway and the CLI. The build runs
`dpkg-buildpackage` in a Debian 13 container. All three drivers share the
installed sandbox executable. The VM driver uses the supervisor built
into `openshelld` and embeds only static `umoci`.

### Build and install the RPM

Build the `openshell` RPM in a Fedora 44 container with Nix and Docker.
It includes the same CLI, gateway, drivers and runtime artifacts as the
Debian package and links against Fedora's Z3 library. The build writes a
versioned RPM and a copy named `openshell.rpm` to `artifacts/` or the
directory you specify with `nix run .#rpm -- <directory>`.

The RPM build patches Desktop to label each Docker and Podman control
socket for SELinux. This lets the workload reach its shared supervisor
with Fedora's default enforcing policy.

```sh
nix run .#rpm
sudo dnf install ./artifacts/openshell.rpm
```

On first use, [start the local gateway](#start-the-local-gateway).
If you're upgrading from `openshell-gateway`, follow the
[migration instructions](#upgrading-from-openshell-gateway).

### Update the sources

Desktop pins the OpenShell source. To update both, change the Desktop
release tag in `flake.nix` and run the following commands.

```sh
nix flake update desktop
nix run .#update-runtime-artifacts
```

The updater resolves Quay's sandbox image by OpenShell
release tag and the kernel by its Linux LTS version. Commit the resulting
layer digests in `openshell-runtime-artifacts/pins.json` with `flake.lock`.
The updater runs from any directory in this checkout on Linux and on
Apple silicon Macs.

### Runtime artifacts

On Linux, `nix build '.#openshell-runtime-artifacts^*'` builds both outputs.
The default output contains the sandbox executable for all three drivers
and the VM kernel. The `embed` output contains the compressed static
`umoci` binary that Cargo embeds in the VM driver.
The Debian and RPM builds use both outputs directly.

### Formatting

Format the repository and run the flake checks.

```sh
nix fmt
nix flake check
```

### Integration tests

The integration tests require Linux with KVM. OpenShell's `tmachine`
module builds each guest environment on demand. To prepare an environment
without running its tests, use `nix run .#tmachine -- setup ubuntu-docker`.

To check that the test guests boot, run the Ubuntu and Fedora boot tests.

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```

Each command below installs `artifacts/openshell.deb` on Ubuntu or
`artifacts/openshell.rpm` on Fedora in a separate guest with Docker or
rootless Podman. Set `TMACHINE_ARTIFACTS` to use a different package
directory. The test runs a command in a sandbox, checks
that the selected engine runs only the workload container, then deletes the
sandbox.

```sh
nix run .#tmachine -- test ubuntu-docker deb smoke
nix run .#tmachine -- test ubuntu-podman deb smoke-podman
nix run .#tmachine -- test fedora-docker rpm smoke
nix run .#tmachine -- test fedora-podman rpm smoke-podman
```

With nested KVM enabled, run a microVM in Ubuntu or Fedora, check its kernel
release against the Desktop pin and check that a file written just before an
`openshelld` restart survives.

```sh
nix run .#tmachine -- test ubuntu-vm deb smoke-vm
nix run .#tmachine -- test fedora-vm rpm smoke-vm
```
