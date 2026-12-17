# SPDX-License-Identifier: Apache-2.0
#
# A binary from the pinned OpenShell source: the openshell CLI by default, or
# another package, such as the policy prover, which needs Z3.
{
  binName ? "openshell",
  cmake,
  lib,
  libiconv,
  openshellVersion,
  cargoPackage ? "openshell-cli",
  pkg-config,
  protobuf,
  rustPlatform,
  src,
  z3 ? null,
}:
rustPlatform.buildRustPackage {
  pname = binName;
  version = openshellVersion;
  inherit src;
  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    allowBuiltinFetchGit = true;
  };
  buildInputs = lib.optional (z3 != null) z3;
  nativeBuildInputs = [
    cmake
    pkg-config
    protobuf
    rustPlatform.bindgenHook
  ];
  cargoBuildFlags = [
    "--package"
    cargoPackage
    "--bin"
    binName
  ];
  # The workspace version is a 0.0.0 placeholder that core's release builds
  # replace. The prover reports it as its version.
  postPatch = ''
    sed -E -i '/^\[workspace\.package\]/,/^\[/{s/^version[[:space:]]*=[[:space:]]*".*"/version = "${openshellVersion}"/}' Cargo.toml
  '';
  env.OPENSHELL_GIT_VERSION = openshellVersion;
  # Use the system libiconv so the binary has no /nix/store references.
  preFixup = ''
    install_name_tool -change ${libiconv}/lib/libiconv.2.dylib /usr/lib/libiconv.2.dylib $out/bin/${binName}
  '';
  doCheck = false;
}
