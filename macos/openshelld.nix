# SPDX-License-Identifier: Apache-2.0
{
  cmake,
  lib,
  libiconv,
  openshell,
  openshellVersion,
  pkg-config,
  protobuf,
  runtimeArtifacts,
  rustPlatform,
  src,
  z3,
}:
let
  # Core links Z3 statically so the binary has no native dependency.
  z3Static = (z3.override { pythonBindings = false; }).overrideAttrs (old: {
    cmakeFlags = (old.cmakeFlags or [ ]) ++ [
      "-DZ3_BUILD_LIBZ3_SHARED=OFF"
      "-DZ3_BUILD_PYTHON_BINDINGS=OFF"
    ];
  });

  lock = lib.importTOML "${src}/Cargo.lock";
  gitSource = "git+https://github.com/ai-openshell/openshell#";
  # Several OpenShell crates read files outside their own directory, such as
  # ../../proto, which a vendored git dependency lacks. Build them from the
  # full OpenShell source instead.
  crates = map (p: p.name) (lib.filter (p: lib.hasPrefix gitSource (p.source or "")) lock.package);
  patch = lib.concatMapStrings (name: ''
    ${name} = { path = "${openshell}/crates/${name}" }
  '') crates;
in
rustPlatform.buildRustPackage {
  pname = "openshelld";
  version = "0";
  inherit src;
  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };
  nativeBuildInputs = [
    cmake
    pkg-config
    protobuf
    rustPlatform.bindgenHook
  ];
  buildInputs = [ z3Static ];
  buildNoDefaultFeatures = true;
  buildFeatures = [
    "defaults-without-telemetry"
  ];
  buildAndTestSubdir = "crates/openshell-desktop";
  cargoBuildFlags = [
    "--bin"
    "openshelld"
  ];
  postPatch = ''
    chmod u+w .
    mkdir -p .cargo
    cat >>.cargo/config.toml <<'EOF'
    [patch."https://github.com/ai-openshell/openshell"]
    ${patch}EOF
  '';
  # Use the system libiconv so the binary has no /nix/store references; the
  # fixup phase signs it again.
  preFixup = ''
    install_name_tool -change ${libiconv}/lib/libiconv.2.dylib /usr/lib/libiconv.2.dylib $out/bin/openshelld
  '';
  # The VM driver embeds the compressed supervisor and umoci.
  env.OPENSHELL_VM_RUNTIME_COMPRESSED_DIR = runtimeArtifacts.embed;
  env.OPENSHELL_IMAGE_TAG = openshellVersion;
  doCheck = false;
}
