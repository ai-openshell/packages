# SPDX-License-Identifier: Apache-2.0
#
# The openshell CLI, built from the pinned OpenShell source.
{
  cmake,
  libiconv,
  openshellVersion,
  pkg-config,
  protobuf,
  rustPlatform,
  src,
}:
rustPlatform.buildRustPackage {
  pname = "openshell";
  version = openshellVersion;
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
  cargoBuildFlags = [
    "--package"
    "openshell-cli"
    "--bin"
    "openshell"
  ];
  env.OPENSHELL_GIT_VERSION = openshellVersion;
  # Use the system libiconv so the binary has no /nix/store references.
  preFixup = ''
    install_name_tool -change ${libiconv}/lib/libiconv.2.dylib /usr/lib/libiconv.2.dylib $out/bin/openshell
  '';
  doCheck = false;
}
