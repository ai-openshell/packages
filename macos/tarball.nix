# SPDX-License-Identifier: Apache-2.0
#
# The release tarball the Homebrew formula installs. The formula signs
# openshelld with the Hypervisor entitlement and fills in the paths in
# gateway.toml, because Homebrew chooses where the files go.
{
  entitlements,
  gnutar,
  openshell,
  openshell-prover,
  openshelld,
  runCommand,
  runtimeArtifacts,
  version,
}:
let
  name = "openshell-${version}-aarch64-apple-darwin";
in
runCommand "${name}.tar.gz" { nativeBuildInputs = [ gnutar ]; } ''
  root=${name}
  mkdir -p $root/bin $root/libexec $root/etc $root/share
  cp ${openshell}/bin/openshell ${openshell-prover}/bin/openshell-prover \
    ${openshelld}/bin/openshelld $root/bin/
  cp ${runtimeArtifacts}/openshell-sandbox ${runtimeArtifacts}/vm-kernel $root/libexec/
  cp ${./gateway.toml} $root/etc/gateway.toml
  cp ${entitlements} $root/share/entitlements.plist
  tar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@1 -czf $out $root
''
