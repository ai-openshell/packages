<!-- SPDX-License-Identifier: Apache-2.0 -->

# OpenShell packages

The OpenShell Debian and RPM packages install the `openshell` CLI and the
`openshelld` gateway. You can run sandboxes locally with Docker, Podman
or microVMs.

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

## Run the gateway as a container

The `quay.io/ai-openshell/openshelld` image runs `openshelld` with the Docker and
Podman drivers. It does not support the microVM driver. The `gateway` image
from OpenShell is a different gateway, with the Kubernetes driver, and is the
one the Helm chart installs. The image holds `openshell-sandbox`, so
you do not need to download it. To use another binary, mount it over
`/usr/lib/openshell/openshell-sandbox` or set `sandbox_runtime_path` in a
drop-in file in `/etc/openshell/gateway.d`.

The sandboxes run on the host's container engine, not inside the gateway
container. The gateway talks to the engine's socket, and the engine bind-mounts
two directories into the sandboxes. Mount each at the **same path** as on the
host:

- The data directory, which holds the certificates. Set `HOME` to it.
- The runtime directory, which holds the shared supervisor state. Set
  `XDG_RUNTIME_DIR` to it. The path must be at most 45 bytes, because Unix
  socket paths have a length limit. With rootless Podman, use the user's own
  runtime directory, such as `/run/user/1000`, which also holds the API socket.

For example, with Docker:

```sh
data_dir="$HOME/.local/share/openshell-gateway"
run_dir="/tmp/openshell-run-$(id -u)"
mkdir -p "$data_dir" "$run_dir"

docker run --rm --user "$(id -u)" -v "$data_dir:$data_dir" -e HOME="$data_dir" \
  quay.io/ai-openshell/openshelld:latest generate-certs --output-dir "$data_dir/tls"

docker run -d --name openshell-gateway --user "$(id -u)" \
  --group-add "$(stat -c %g /var/run/docker.sock)" \
  -p 127.0.0.1:17670:8080 \
  -v "$data_dir:$data_dir" -v "$run_dir:$run_dir" \
  -v /var/run/docker.sock:/var/run/docker.sock \
  -e HOME="$data_dir" -e XDG_RUNTIME_DIR="$run_dir" \
  -e OPENSHELL_COMPUTE_DRIVER=docker -e OPENSHELL_LOCAL_TLS_DIR="$data_dir/tls" \
  quay.io/ai-openshell/openshelld:latest
```

Without the runtime directory mount, the Docker driver cannot share the
supervisor state with the sandboxes and the gateway exits at startup.

With Podman, the supervisor containers call back to `127.0.0.1` on the
gateway's in-container port, so publish the same port number on the host
(`-p 127.0.0.1:8080:8080`). On SELinux hosts, also add
`--security-opt label=type:container_runtime_t` so the container can read the
data directory and use the Podman socket.

The integration tests run these flows with Docker and rootless Podman. Build
the image with `nix run .#image`, which needs Docker.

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

With nested KVM enabled, run a microVM in Ubuntu or Fedora and check its kernel
release against the Desktop pin.

```sh
nix run .#tmachine -- test ubuntu-vm deb smoke-vm
nix run .#tmachine -- test fedora-vm rpm smoke-vm
```
