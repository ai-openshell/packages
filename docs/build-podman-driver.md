<!-- SPDX-License-Identifier: Apache-2.0 -->

# Building the Podman Driver from Source on Fedora

This guide documents how to build `openshell-driver-podman` from the OpenShell `v0.1.11` source on a clean Fedora system and verify it with a `v0.1.11` gateway running rootless Podman.

## Verified Environment

| Component | Verified Value |
|---|---|
| Distribution | Fedora release 44 (Forty Four) |
| Architecture | `x86_64` |
| Rust / Cargo | `rustc 1.100.0` / `cargo 1.100.0` (`1.100.0-1.fc44`) |
| Podman | `5.8.9` (rootless, `cgroups v2`, `netavark`, `pasta`) |
| Source Tag | `ai-openshell/openshell` `v0.1.11` |
| Linux Kernel (runtime test) | `6.18.58.1` (cgroups v2 and Linux 6.2+ / Landlock ABI v3+ required at runtime) |

> **Rust toolchain note:** `rust-toolchain.toml` in OpenShell `v0.1.11` specifies channel `1.95.0` for `rustup`. On Fedora 44 without `rustup`, the distro `rust` and `cargo` packages (`1.100.0`) build `openshell-driver-podman` and pass its library unit tests cleanly.

## 1. Install Build Dependencies

On a clean Fedora system or container, install the required build tools:

```shell
sudo dnf install -y git gcc cmake rust cargo
```

- `git` — fetches OpenShell `v0.1.11` and lets `openshell-core`'s build script derive the `0.1.11` version metadata from the tag.
- `gcc`, `cmake` — required by `aws-lc-sys` (`aws-lc-rs`) during compilation.
- `rust`, `cargo` — compiles the Rust workspace crate.

*(Protobuf code generation in `v0.1.11` uses the bundled `protoc-bin-vendored` crate automatically. For offline or RPM builds using a system compiler instead, install `protobuf-compiler` and export `PROTOC=/usr/bin/protoc`.)*

## 2. Clone and Build `openshell-driver-podman`

Clone `ai-openshell/openshell` at tag `v0.1.11` and build only the Podman driver crate in release mode using the checked-in `Cargo.lock`:

```shell
git clone --depth 1 --branch v0.1.11 https://github.com/ai-openshell/openshell.git
cd openshell
cargo build --release --locked -p openshell-driver-podman
```

Verify the resulting binary:

```shell
./target/release/openshell-driver-podman --version
# openshell-driver-podman 0.1.11
```

Optional — run the driver crate's library unit tests:

```shell
cargo test --locked -p openshell-driver-podman --lib
```

## 3. Install the Driver Binary

In `v0.1.11`, `openshell-gateway` launches `openshell-driver-podman` as a subprocess and searches these locations in order:

1. `driver_dir` in `[openshell.gateway]` (if configured in `gateway.toml`)
2. `<gateway-prefix>/libexec` and `<gateway-prefix>/libexec/openshell`
3. `~/.local/libexec/openshell`
4. `/usr/libexec/openshell`, `/usr/local/libexec/openshell`, and `/usr/local/libexec`
5. Next to the `openshell-gateway` executable

Install the built binary into `~/.local/libexec/openshell`:

```shell
mkdir -p ~/.local/libexec/openshell
install -m 0755 ./target/release/openshell-driver-podman ~/.local/libexec/openshell/openshell-driver-podman
```

## 4. Verify with a `v0.1.11` Gateway and Rootless Podman

### Configure rootless Podman

Install Podman and verify rootless mode, `cgroups v2`, subordinate IDs, and the user socket:

```shell
sudo dnf install -y podman
podman info --format 'CgroupsVersion={{.Host.CgroupsVersion}} Rootless={{.Host.Security.Rootless}}'
# Expected: CgroupsVersion=v2 Rootless=true
```

Ensure your non-root user has subordinate UID/GID ranges:

```shell
grep "^$USER:" /etc/subuid /etc/subgid
```

If either output is empty, add ranges with `sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$USER"`. Then enable the user Podman socket:

```shell
systemctl --user enable --now podman.socket
```

> **WSL2 / container host note:** OpenShell sandboxes require `cgroups v2` and **Linux 6.2+** (Landlock ABI v3 or newer). On older kernels (such as Linux 5.15 with Landlock ABI v1), the driver connects to Podman, but sandbox startup fails the Landlock probe.

### Install the `v0.1.11` gateway and CLI

Download and install the matching `v0.1.11` `openshell-gateway` and `openshell` CLI binaries (without downloading `openshell-driver-podman`; on `aarch64`, replace `x86_64` with `aarch64` in the tarball names):

```shell
mkdir -p ~/.local/bin /tmp/openshell-v0.1.11
cd /tmp/openshell-v0.1.11
curl -fsSLO https://github.com/ai-openshell/openshell/releases/download/v0.1.11/openshell-x86_64-unknown-linux-musl.tar.gz
curl -fsSLO https://github.com/ai-openshell/openshell/releases/download/v0.1.11/openshell-gateway-x86_64-unknown-linux-gnu.tar.gz
tar -xzf openshell-x86_64-unknown-linux-musl.tar.gz -C ~/.local/bin
tar -xzf openshell-gateway-x86_64-unknown-linux-gnu.tar.gz -C ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
```

### Configure and start the gateway

Create `~/.config/openshell/gateway.toml` pinning the Podman driver and pointing `driver_dir` to your built binary:

```shell
mkdir -p ~/.config/openshell ~/.local/state/openshell/tls
cat > ~/.config/openshell/gateway.toml << EOF
[openshell]
version = 2

[openshell.gateway]
compute_driver = "podman"
driver_dir = "$HOME/.local/libexec/openshell"

[openshell.drivers.podman]
health_check_interval_secs = 10
EOF
```

Validate configuration, generate local TLS certificates, and start the gateway under your user systemd session:

```shell
openshell-gateway config preflight
openshell-gateway generate-certs --output-dir ~/.local/state/openshell/tls --server-san host.openshell.internal
systemd-run --user --unit=openshell-gateway-test --property=WorkingDirectory="$HOME" \
  --setenv=HOME="$HOME" --setenv=XDG_RUNTIME_DIR="/run/user/$(id -u)" \
  "$HOME/.local/bin/openshell-gateway"
```

Confirm the gateway started the Podman driver:

```shell
journalctl --user -u openshell-gateway-test -n 30 --no-pager
```

Look for `Connected to Podman cgroup_version=v2 network_backend=netavark rootless=true` and `Compute driver connected configured_driver=podman advertised_driver=podman`.

### Register the gateway and create a sandbox

```shell
openshell gateway add --local https://127.0.0.1:17670
openshell status

openshell sandbox create --detach --name verify-podman -- /bin/sleep 120
openshell sandbox list
podman ps --format '{{.Names}} | {{.Image}} | {{.Status}}'
openshell sandbox exec verify-podman --no-tty -- /bin/sh -c 'echo SANDBOX_OK && id'
```

Clean up the test sandbox and temporary gateway service:

```shell
openshell sandbox delete verify-podman
systemctl --user stop openshell-gateway-test.service
```
