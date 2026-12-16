# SPDX-License-Identifier: Apache-2.0
#
# The source tree that `dpkg-buildpackage` builds the package from: the Debian
# packaging, the Desktop and OpenShell sources and the container build script.
{
  callPackage,
  desktop,
  lib,
  runCommand,
}:
let
  runtime = callPackage ./vm-runtime.nix { inherit desktop; };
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
  cp -r ${desktop.inputs.openshell} $out/openshell
  cp -r ${runtime} $out/vm-runtime
  printf %s ${desktop.inputs.openshell.rev} >$out/openshell-rev
  cp ${./build.sh} $out/build.sh
''
