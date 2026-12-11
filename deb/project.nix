# SPDX-License-Identifier: Apache-2.0
#
# The source tree that `dpkg-buildpackage` builds the package from: the Debian
# packaging, the pinned desktop source and the script that builds them in a
# Debian container.
{
  desktop,
  lib,
  runCommand,
}:
let
  cargo = lib.importTOML "${desktop}/Cargo.toml";
  # desktop has no releases; '~' sorts a snapshot before any release.
  version = "0.0.0~git${lib.substring 0 8 desktop.lastModifiedDate}.${desktop.shortRev}-1";
in
runCommand "openshell-deb-project" { } ''
  mkdir $out
  cp -r ${./debian} $out/debian
  chmod u+w $out/debian
  cat >$out/debian/changelog <<EOF
  openshell (${version}) unstable; urgency=medium

    * Snapshot build.

   -- NVIDIA OpenShell Maintainers <openshell@nvidia.com>  $(date -uR -d @${toString desktop.lastModified})
  EOF
  cp -r ${desktop} $out/desktop
  printf %s ${cargo.workspace.dependencies.openshell-core.rev} >$out/openshell-rev
  cp ${./build.sh} $out/build.sh
''
