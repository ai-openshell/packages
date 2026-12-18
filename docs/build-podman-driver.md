<!-- SPDX-License-Identifier: Apache-2.0 -->

# Building the Podman Driver from Source on Fedora

This guide is the manual route for building and testing the standalone
`openshell-driver-podman` subprocess from
[`ai-openshell/desktop`](https://github.com/ai-openshell/desktop) on a clean
Fedora system without installing the RPM package.

If you want the standard packaged installation instead (which installs the
`openshell` CLI and the unified `openshelld` gateway with compute drivers linked
in-process), see the [README](../README.md). The Fedora RPM definition in
[`rpm/openshell.spec`](../rpm/openshell.spec) already builds from `desktop`
with `cargo build --release --locked` and verifies the built binary versions in
`%check`. The current pinned `desktop` release tag, `openshell` revision, and
shared runtime artifacts live in [`flake.nix`](../flake.nix) and
[`openshell-runtime-artifacts/pins.json`](../openshell-runtime-artifacts/pins.json).

Build `openshell-driver-podman` manually when preparing distro packages,
targeting a different system baseline, or testing driver changes.

## 1. Install Build Dependencies

On a clean Fedora system or container, install the required build tools:

```shell
sudo dnf install -y git gcc cmake rust cargo
```

- `git` — clones `ai-openshell/desktop`, lets Cargo fetch its locked
  `ai-openshell/openshell` git dependencies from `Cargo.lock`, and lets
  `openshell-core`'s build script derive version metadata.
- `gcc`, `cmake` — required by `aws-lc-sys` (`aws-lc-rs`) during compilation.
- `rust`, `cargo` — compiles the Rust workspace crate. Ensure the installed
  compiler satisfies the minimum Rust version in `desktop`'s `Cargo.toml`
  (see [`rpm/openshell.spec`](../rpm/openshell.spec) and `desktop`'s
  `rust-toolchain.toml` for the packaging and upstream toolchain baselines).

*(Protobuf code generation uses the bundled `protoc-bin-vendored` crate
automatically. For offline or RPM builds using a system compiler instead,
install `protobuf-compiler` and export `PROTOC=/usr/bin/protoc`.)*

## 2. Clone and Build `openshell-driver-podman`

Set `OPENSHELL_VERSION` to the
[`ai-openshell/desktop`](https://github.com/ai-openshell/desktop) release tag
you are targeting (check [`flake.nix`](../flake.nix) for the tag currently
pinned by this repository), clone into a disk-backed build directory, and build
only the Podman driver crate in release mode using the checked-in `Cargo.lock`:

```shell
OPENSHELL_VERSION=v0.1.14-pre.2   # the release you are packaging
export OPENSHELL_IMAGE_TAG="${OPENSHELL_VERSION#v}"

git clone --branch "$OPENSHELL_VERSION" --depth 1 https://github.com/ai-openshell/desktop.git
cd desktop
cargo build --release --locked -p openshell-driver-podman
```

- Exporting `OPENSHELL_IMAGE_TAG="${OPENSHELL_VERSION#v}"` compiles the matching
  default supervisor image tag (`quay.io/ai-openshell/supervisor:<version>`)
  into `openshell-core`; without it, Cargo git checkouts default
  `supervisor_image` to `:dev`.
- Avoid cloning and building inside `/tmp` if `/tmp` is a size-limited
  `tmpfs`, because Cargo's `target/` directory for release and test builds can
  exceed several gigabytes.

Verify the resulting binary:

```shell
./target/release/openshell-driver-podman --version
```

Optional — run the driver crate's library unit tests:

```shell
cargo test --locked -p openshell-driver-podman --lib
```

## 3. Install the Driver Binary

`openshell-gateway` launches `openshell-driver-podman` as a subprocess and
searches these locations in order:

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

## 4. Verify with a Matching Gateway and Rootless Podman

### Configure rootless Podman

Install Podman and verify rootless mode, `cgroups v2`, subordinate IDs, and the
user socket:

```shell
sudo dnf install -y podman
podman info --format 'CgroupsVersion={{.Host.CgroupsVersion}} Rootless={{.Host.Security.Rootless}}'
# Expected: CgroupsVersion=v2 Rootless=true
```

Ensure your non-root user has subordinate UID/GID ranges:

```shell
grep "^$USER:" /etc/subuid /etc/subgid
```

If either output is empty, add ranges with
`sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$USER"`.
Then enable the user Podman socket:

```shell
systemctl --user enable --now podman.socket
```

> **WSL2 / container host note:** OpenShell sandboxes require `cgroups v2` and
> **Landlock ABI 3 or newer, which usually means Linux 6.2 or newer, with
> Landlock enabled** (see the
> [OpenShell support matrix](https://github.com/ai-openshell/openshell/blob/main/docs/about/support-matrix.mdx#kernel-requirements)).
> A kernel version alone does not establish support: on older kernels or hosts
> with Landlock disabled, the driver connects to Podman, but sandbox startup
> fails the Landlock probe.

### Install the matching gateway, CLI, and `openshell-sandbox`

Keep `OPENSHELL_VERSION` set to the same release tag built in section 2 so the
driver, gateway, CLI, and sandbox binary come from the same release.
`openshell-driver-podman` also requires `sandbox_runtime_path` pointing to a
static Linux `openshell-sandbox` executable on the host.

> **Stable releases vs. prerelease tags:** `ai-openshell/openshell` publishes
> GitHub Release tarballs only for stable releases (`v*.*.*`). Prerelease tags
> (such as `v0.1.14-pre.2`) do not have tarball assets under
> `/releases/download/`, and instead publish their git tag and
> `quay.io/ai-openshell/{sandbox,supervisor,gateway}:<version>` OCI images
> (matching [`openshell-runtime-artifacts/pins.json`](../openshell-runtime-artifacts/pins.json)).

#### Option A: Prerelease tag (for example `v0.1.14-pre.2`)

Extract the static `openshell-sandbox` binary from Quay via Podman:

```shell
OPENSHELL_VERSION="${OPENSHELL_VERSION:-v0.1.14-pre.2}"

cid=$(podman create --entrypoint="" "quay.io/ai-openshell/sandbox:${OPENSHELL_VERSION#v}" /openshell-sandbox)
podman cp "$cid:/openshell-sandbox" ~/.local/libexec/openshell/openshell-sandbox
podman rm -f "$cid"
chmod 0755 ~/.local/libexec/openshell/openshell-sandbox
```

Build the matching `openshell` CLI and `openshell-gateway` from
[`ai-openshell/openshell`](https://github.com/ai-openshell/openshell) at the
same `OPENSHELL_VERSION` tag inside a disk-backed build directory (installing the
extra build dependencies listed in [`rpm/openshell.spec`](../rpm/openshell.spec)
for `openshell-server`):

```shell
sudo dnf install -y gcc-c++ pkgconf-pkg-config python3 z3-devel

mkdir -p ~/.local/bin
git clone --branch "$OPENSHELL_VERSION" --depth 1 https://github.com/ai-openshell/openshell.git "openshell-${OPENSHELL_VERSION}"
cd "openshell-${OPENSHELL_VERSION}"
export OPENSHELL_IMAGE_TAG="${OPENSHELL_VERSION#v}"
cargo build -j 2 --release --locked -p openshell-cli
cargo build -j 1 --release --locked -p openshell-gateway
install -m 0755 ./target/release/openshell ~/.local/bin/openshell
install -m 0755 ./target/release/openshell-gateway ~/.local/bin/openshell-gateway
export PATH="$HOME/.local/bin:$PATH"
```

*(Building `openshell-cli` and `openshell-gateway` sequentially with `-j 2` /
`-j 1` keeps peak compiler and linker memory modest on smaller VMs; raise `-j`
on larger hosts.)*

#### Option B: Stable release (`v*.*.*` with GitHub Release tarballs)

When `OPENSHELL_VERSION` from section 2 is a stable release that publishes
GitHub Release tarballs on `ai-openshell/openshell` (without downloading a
standalone Podman driver tarball; on `aarch64`, replace `x86_64` with `aarch64`):

```shell
mkdir -p ~/.local/bin "/tmp/openshell-${OPENSHELL_VERSION}"

cd "/tmp/openshell-${OPENSHELL_VERSION}"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-x86_64-unknown-linux-musl.tar.gz"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-checksums-sha256.txt"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-gateway-x86_64-unknown-linux-gnu.tar.gz"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-gateway-checksums-sha256.txt"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-sandbox-x86_64-unknown-linux-musl.tar.gz"
curl -fsSLO "https://github.com/ai-openshell/openshell/releases/download/${OPENSHELL_VERSION}/openshell-sandbox-checksums-sha256.txt"
sha256sum --check --ignore-missing openshell-checksums-sha256.txt
sha256sum --check --ignore-missing openshell-gateway-checksums-sha256.txt
sha256sum --check --ignore-missing openshell-sandbox-checksums-sha256.txt
tar -xzf openshell-x86_64-unknown-linux-musl.tar.gz -C ~/.local/bin
tar -xzf openshell-gateway-x86_64-unknown-linux-gnu.tar.gz -C ~/.local/bin
tar -xzf openshell-sandbox-x86_64-unknown-linux-musl.tar.gz -C ~/.local/libexec/openshell
chmod 0755 ~/.local/libexec/openshell/openshell-sandbox
export PATH="$HOME/.local/bin:$PATH"
```

### Configure and start the gateway

Create `~/.config/openshell/gateway.toml` pinning the Podman driver and
`sandbox_runtime_path`. Setting `driver_dir` is optional when you install into
`~/.local/libexec/openshell` (the gateway already searches that directory by
default via `default_driver_search_dirs`); it is included below to make the
path explicit or point to another custom directory:

```shell
mkdir -p ~/.config/openshell ~/.local/state/openshell/tls
cat > ~/.config/openshell/gateway.toml << EOF
[openshell]
version = 2

[openshell.gateway]
compute_driver = "podman"
driver_dir = "$HOME/.local/libexec/openshell"

[openshell.drivers.podman]
sandbox_runtime_path = "$HOME/.local/libexec/openshell/openshell-sandbox"
health_check_interval_secs = 10
EOF
```

Validate configuration, generate local TLS certificates, and start the gateway
under your user systemd session (passing `--collect` so failed units do not
linger):

```shell
openshell-gateway config preflight
openshell-gateway generate-certs --output-dir ~/.local/state/openshell/tls --server-san host.openshell.internal
systemd-run --user --collect --unit=openshell-gateway-test --property=WorkingDirectory="$HOME" \
  --setenv=HOME="$HOME" --setenv=XDG_RUNTIME_DIR="/run/user/$(id -u)" \
  "$HOME/.local/bin/openshell-gateway"
```

Confirm the gateway started the Podman driver:

```shell
journalctl --user -u openshell-gateway-test -n 40 --no-pager
```

Look for `Connected to Podman cgroup_version=v2 network_backend=netavark rootless=true`
and `Compute driver connected configured_driver=podman advertised_driver=podman`.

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

Stopping the test service leaves the local CLI gateway registration
(`openshell`), `~/.config/openshell/gateway.toml`, generated TLS and gateway
state files under `~/.local/state/openshell`, any temporary download directory
`"/tmp/openshell-${OPENSHELL_VERSION}"`, and any Podman images pulled for the
test sandbox behind. To reset everything before a second run, also remove those
optional test artifacts:

```shell
openshell gateway remove openshell
rm -f ~/.config/openshell/gateway.toml
rm -rf ~/.local/state/openshell/tls ~/.local/state/openshell/gateway "/tmp/openshell-${OPENSHELL_VERSION}"
podman image ls
# Optionally remove pulled test images with: podman rmi <image-id>
```

## Last Verified With

| Component | Value |
|---|---|
| `OPENSHELL_VERSION` / `desktop` tag | `v0.1.14-pre.2` (`0d6eb9cc`) |
| Pinned `openshell` commit (`Cargo.lock`) | `a1efbb38` (`v0.1.14-pre.2`) |
| Distribution | Fedora release 44 (Forty Four) |
| Architecture | `x86_64` |
| Linux Kernel (runtime test) | `6.18.58.1-microsoft-standard-WSL2` (`cgroups v2`, Landlock enabled) |
| Rust / Cargo | `rustc 1.100.0` / `cargo 1.100.0` (`1.100.0-1.fc44`) |
| Podman | `5.8.9` (rootless, `cgroups v2`, `netavark`, `pasta`) |
| Built driver `--version` | `openshell-driver-podman 0.0.1-dev.2355+ga1efbb383` (built with `OPENSHELL_IMAGE_TAG=0.1.14-pre.2`) |
| Driver library unit tests | `254 passed; 0 failed; 0 ignored` (`cargo test --locked -p openshell-driver-podman --lib`) |
| Runtime E2E (Option A) | `openshell-gateway 0.1.14-pre.2`, `openshell 0.1.14-pre.2`, `openshell-sandbox 0.1.14-pre.2` (`quay.io/ai-openshell/sandbox:0.1.14-pre.2`), supervisor `quay.io/ai-openshell/supervisor:0.1.14-pre.2`, workload `nvcr.io/nvidia/base/ubuntu:24.04` (`Ready`, `openshell sandbox exec` -> `SANDBOX_OK`) |
