<!-- SPDX-License-Identifier: Apache-2.0 -->

# OpenShell packages

The OpenShell Debian and RPM packages and the macOS Homebrew formula install
the `openshell` CLI and the `openshelld` gateway. You can run sandboxes
locally with Docker, Podman or microVMs.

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

### Install on macOS

On a Mac with Apple silicon and [Homebrew](https://brew.sh), run the same
command **as your normal user**, not as root: Homebrew refuses to run as
root. The installer downloads the release's Homebrew formula into a local
`nvidia/openshell` tap, installs or upgrades `openshell`, starts the
gateway with `brew services` and registers it with the CLI. `VERSION`
and `CHANNEL` work as on Linux. Intel Macs are not supported.

Homebrew's own `openshell` formula builds core's gateway from source and
installs the same `openshell` and `openshell-prover` binaries, so the two
conflict. If it is installed, the installer stops and asks you to run
`brew uninstall openshell` first. This formula's tap-qualified name is
`nvidia/openshell/openshell`.

```sh
curl -fsSL https://raw.githubusercontent.com/ai-openshell/packages/main/install.sh | bash
```

Check that the CLI can reach the gateway.

```sh
openshell status
```

The service runs `openshelld` as a launchd agent. Restart it with
`brew services restart openshell`. Its logs are in
`$(brew --prefix)/var/log/openshell`. The VM driver needs the Hypervisor
entitlement, which the formula applies to `openshelld` when it installs.

## Start the local gateway

On macOS, the installer has already started and registered the gateway.
The rest of this section is for Linux.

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

On macOS, the same drop-in directory applies. The formula provides the VM
kernel and sandbox executable paths in `$(brew --prefix)/etc/openshell/gateway.toml`
and supports Docker and the VM driver. To select a driver, create
`~/.config/openshell/gateway.d/10-driver.toml` with the settings above,
then restart the service with `brew services restart openshell`. Environment
variables go in `~/.config/openshell/gateway.env`.

## Uninstall OpenShell

On Debian or Ubuntu, run `sudo apt remove openshell`. On Fedora, run
`sudo dnf remove openshell`. On macOS, run the following commands as your
normal user.

```sh
brew services stop openshell
brew uninstall openshell
```

Your sandboxes, certificates and gateway database stay in
`~/.local/state/openshell` (or `$XDG_STATE_HOME/openshell`), and your
configuration in `~/.config/openshell`. Remove them to delete that data.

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
Nix assembles the Desktop source and fetches the guest kernel, sandbox and
supervisor from pinned Quay layers. Cargo fetches the OpenShell commit that
Desktop pins, for both the gateway and the CLI. The build runs
`dpkg-buildpackage` in a Debian 13 container. All three drivers share the
installed sandbox executable. The VM driver embeds the supervisor and
static `umoci`.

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

### Build the macOS tarball and formula

On an Apple silicon Mac with Nix, build the release tarball and the Homebrew
formula that installs it.

```sh
nix build .#macos .#macos-formula
```

The tarball holds `openshell`, `openshell-prover`, `openshelld`, the guest
kernel and the sandbox executable. It is built from the same pinned Desktop and OpenShell sources as
the other packages, with Z3 linked statically and no references to the Nix
store. The formula's URL points at the matching GitHub release and its
checksum comes from the tarball. CI attaches both to the release, but does not
publish the formula to a tap.

GitHub's macOS runners cannot start a VM, so CI only checks the binaries.
To test a sandbox, extract the tarball, sign `openshelld` with
`share/entitlements.plist` using `codesign --force -s -`, fill in the
`@libexec@` placeholder in `etc/gateway.toml` and start the gateway on a
spare port. Override `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_CONFIG_HOME`,
not only `HOME`: the gateway uses them, and without them a test gateway shares
state with your own.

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

`nix build '.#openshell-runtime-artifacts^*'` builds both outputs. On a
Mac it builds the aarch64 Linux guest artifacts, with `umoci` cross-built.
The default output contains the sandbox executable for all three drivers
and the VM kernel. The `embed` output contains the compressed supervisor
and static `umoci` that Cargo embeds in the VM driver.
The Debian and RPM builds use both outputs directly.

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

Each command below installs `artifacts/openshell.deb` on Ubuntu or
`artifacts/openshell.rpm` on Fedora in a separate guest with Docker or
rootless Podman. The test runs a command in a sandbox, checks
that the selected engine runs only the workload container, then deletes the
sandbox.

```sh
nix run .#tmachine -- test ubuntu-docker deb smoke
nix run .#tmachine -- test ubuntu-podman deb smoke-podman
nix run .#tmachine -- test fedora-docker rpm smoke
nix run .#tmachine -- test fedora-podman rpm smoke-podman
```

With nested KVM enabled, run a microVM in Ubuntu or Fedora and check its kernel
release against the Desktop pin.

```sh
nix run .#tmachine -- test ubuntu-vm deb smoke-vm
nix run .#tmachine -- test fedora-vm rpm smoke-vm
```
