# SPDX-License-Identifier: Apache-2.0
{ version }:
let
  # Rust comes from the rust-deps part and each source's rust-toolchain.toml.
  rust = {
    after = [ "rust-deps" ];
    plugin = "rust";
    rust-channel = "none";
  };
  # The default supervisor image tag; without it the gateway uses :dev.
  # Variables exported in override-build do not reach the plugin's build, so
  # set it through a Cargo config above the build directory.
  setImageTag = ''
    mkdir -p ../.cargo
    printf '[env]\nOPENSHELL_IMAGE_TAG = "%s"\n' '${version}' >../.cargo/config.toml
  '';
in
{
  # Installs rustup in ~/.cargo, which the rust plugin puts on PATH, so the rust
  # parts build where the rustup snap cannot be installed, such as in the
  # snapcraft container.
  rust-deps = {
    plugin = "nil";
    build-packages = [
      "build-essential"
      "curl"
      "pkg-config"
    ];
    override-pull = ''
      curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs |
        sh -s -- -y --profile minimal --default-toolchain 1.95.0
    '';
  };

  openshell = rust // {
    source = "sources/openshell";
    source-type = "local";
    rust-path = [
      "crates/openshell-cli"
      "crates/openshell-gateway"
      "crates/openshell-prover-cli"
    ];
    build-packages = [ "libz3-dev" ];
    stage-packages = [ "libz3-4" ];
    override-pull = ''
      craftctl default
      sed -i 's/^version = "0.0.0"$/version = "${version}"/' Cargo.toml
    '';
    override-build = setImageTag + ''
      craftctl default
      install -D -m 0644 LICENSE README.md -t "$CRAFT_PART_INSTALL/usr/share/doc/openshell"
    '';
  };

  # The gateway launches the Docker driver as a subprocess. It finds it in
  # $SNAP/libexec/openshell, next to the gateway's prefix.
  docker-driver = rust // {
    source = "sources/desktop";
    source-type = "local";
    rust-path = [ "crates/openshell-driver-docker" ];
    override-build = setImageTag + ''
      craftctl default
    '';
    organize."bin/openshell-driver-docker" = "libexec/openshell/openshell-driver-docker";
  };

  local = {
    plugin = "dump";
    source = "snap/local";
    organize = {
      "gateway-wrapper.sh" = "bin/openshell-gateway-wrapper";
      "term.desktop" = "meta/gui/term.desktop";
      "icon.png" = "meta/gui/icon.png";
    };
  };

  # The CLI and the TUI spawn `ssh` to connect to sandboxes. Shipping it avoids
  # relying on the host's ssh-keys interface.
  ssh = {
    plugin = "nil";
    stage-packages = [ "openssh-client" ];
    prime = [ "usr/bin/ssh" ];
  };
}
