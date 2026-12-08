<!-- SPDX-License-Identifier: Apache-2.0 -->

# Building the Podman Driver from Source on Fedora

This guide documents how to build `openshell-driver-podman` from [`ai-openshell/desktop`](https://github.com/ai-openshell/desktop) on a clean Fedora system and verify it with a `v0.1.11` gateway running rootless Podman. For normal installations, you can use the prebuilt `openshell-driver-podman-*` release tarball directly; build from source when preparing distro packages (such as RPMs), targeting a different system baseline, or testing driver changes.

## Verified Environment

| Component | Verified Value |
|---|---|
| Distribution | Fedora release 44 (Forty Four) |
| Architecture | `x86_64` |
| Rust / Cargo | `rustc 1.100.0` / `cargo 1.100.0` (`1.100.0-1.fc44`) |
| Podman | `5.8.9` (rootless, `cgroups v2`, `netavark`, `pasta`) |
| Driver Source | [`ai-openshell/desktop`](https://github.com/ai-openshell/desktop) (`main` at `fdfce53`, pinned OpenShell commit `bd934a63`) |
| Gateway / CLI (runtime test) | `ai-openshell/openshell` `v0.1.11` |
| Linux Kernel (runtime test) | `6.18.58.1` (`cgroups v2` and Landlock ABI 3 or newer, with Landlock enabled, required at runtime) |

> **Rust toolchain note:** `rust-toolchain.toml` in `ai-openshell/desktop` specifies channel `1.99.1` for `rustup` (`Cargo.toml` sets `rust-version = "1.94"`). On Fedora 44 without `rustup`, the distro `rust` and `cargo` packages (`1.100.0`) build `openshell-driver-podman` and pass its library unit tests cleanly.

## 1. Install Build Dependencies

On a clean Fedora system or container, install the required build tools:

```shell
sudo dnf install -y git gcc cmake rust cargo
```

- `git` — clones `ai-openshell/desktop`, lets Cargo fetch its pinned `ai-openshell/openshell` git dependencies from `Cargo.lock`, and lets `openshell-core`'s build script derive version metadata (for example, `0.0.1-dev.2275+gbd934a63e`).
- `gcc`, `cmake` — required by `aws-lc-sys` (`aws-lc-rs`) during compilation.
- `rust`, `cargo` — compiles the Rust workspace crate.

*(Protobuf code generation uses the bundled `protoc-bin-vendored` crate automatically. For offline or RPM builds using a system compiler instead, install `protobuf-compiler` and export `PROTOC=/usr/bin/protoc`.)*

## 2. Clone and Build `openshell-driver-podman`

Clone `ai-openshell/desktop` (verified at `main` commit `fdfce53`; `ai-openshell/desktop` does not yet publish release tags) into a disk-backed directory and build only the Podman driver crate in release mode using the checked-in `Cargo.lock`:

```shell
git clone --depth 1 https://github.com/ai-openshell/desktop.git
cd desktop
cargo build --release --locked -p openshell-driver-podman
```

> **Note:** Avoid cloning and building inside `/tmp` if `/tmp` is a size-limited `tmpfs` (for example, `1.8G` on Fedora WSL), because debug test builds can run out of space. Also note that `./hack/openshell-rev.sh` prints the pinned `ai-openshell/openshell` commit (`bd934a63e9e6b323fc6b0368cd72e15a6290b024` at `fdfce53`) used by `Cargo.toml`.

Verify the resulting binary:

```shell
./target/release/openshell-driver-podman --version
# e.g. openshell-driver-podman 0.0.1-dev.2275+gbd934a63e
```

Optional — run the driver crate's library unit tests:

```shell
cargo test --locked -p openshell-driver-podman --lib
# test result: ok. 247 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out
```

## 3. Install the Driver Binary

`openshell-gateway` (verified with `v0.1.11`) launches `openshell-driver-podman` as a subprocess and searches these locations in order:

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

> **WSL2 / container host note:** OpenShell sandboxes require `cgroups v2` and **Landlock ABI 3 or newer, which usually means Linux 6.2 or newer, with Landlock enabled** (see the [OpenShell support matrix](https://github.com/ai-openshell/openshell/blob/main/docs/about/support-matrix.mdx#kernel-requirements)). A kernel version alone does not establish support: on older kernels (such as Linux 5.15 with Landlock ABI v1) or hosts with Landlock disabled, the driver connects to Podman, but sandbox startup fails the Landlock probe.

### Install the gateway and CLI

Download, verify SHA-256 checksums, and install `openshell-gateway` and the `openshell` CLI from an `ai-openshell/openshell` release (verified with `v0.1.11`, without downloading the prebuilt `openshell-driver-podman` tarball; on `aarch64`, replace `x86_64` with `aarch64` in the tarball names):

```shell
OPENSHELL_VERSION=v0.1.11
mkdir -p ~/.local/bin "/tmp/openshell-${OPENSHELL_VERSION}"
cd "/tmp/openshell-${OPENSHELL_VERSION}"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-x86_64-unknown-linux-musl.tar.gz"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-checksums-sha256.txt"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-gateway-x86_64-unknown-linux-gnu.tar.gz"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-gateway-checksums-sha256.txt"
sha256sum --check --ignore-missing openshell-checksums-sha256.txt
sha256sum --check --ignore-missing openshell-gateway-checksums-sha256.txt
tar -xzf openshell-x86_64-unknown-linux-musl.tar.gz -C ~/.local/bin
tar -xzf openshell-gateway-x86_64-unknown-linux-gnu.tar.gz -C ~/.local/bin
export PATH="$HOME/.local/bin:$PATH"
```

### Configure and start the gateway

Create `~/.config/openshell/gateway.toml` pinning the Podman driver. Setting `driver_dir` is optional when you install into `~/.local/libexec/openshell` (the gateway already searches that directory by default via `default_driver_search_dirs`); it is included below to make the path explicit or point to another custom directory:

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

Validate configuration, generate local TLS certificates, and start the gateway under your user systemd session (passing `--collect` so failed units do not linger):

```shell
openshell-gateway config preflight
openshell-gateway generate-certs --output-dir ~/.local/state/openshell/tls --server-san host.openshell.internal
systemd-run --user --collect --unit=openshell-gateway-test --property=WorkingDirectory="$HOME" \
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

Note that stopping the test service leaves the local CLI gateway registration (`openshell`), `~/.config/openshell/gateway.toml`, generated TLS files under `~/.local/state/openshell/tls`, temporary downloads under `/tmp/openshell-*`, and any Podman images pulled for the test sandbox behind. To reset everything before a second run, also remove those optional test artifacts:

```shell
openshell gateway remove openshell
rm -f ~/.config/openshell/gateway.toml
rm -rf ~/.local/state/openshell/tls /tmp/openshell-*
podman image ls
# Optionally remove pulled test images with: podman rmi <image-id>
```
