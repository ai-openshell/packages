# SPDX-License-Identifier: Apache-2.0
#
# The source tree that `dpkg-buildpackage` builds the package from: the Debian
# packaging, the Desktop and OpenShell sources, the runtime and the container build script.
{
  desktop,
  lib,
  runCommand,
  runtimeArtifacts,
  versions,
}:
let
  # Debian sorts '~pre' before the corresponding release.
  version = lib.replaceStrings [ "-" ] [ "~" ] versions.desktop;
in
runCommand "openshell-deb-project" { } ''
  mkdir $out
  cp -r ${./debian} $out/debian
  chmod u+w $out/debian
  cat >$out/debian/changelog <<EOF
  openshell (${version}-1) unstable; urgency=medium

    * Package OpenShell Desktop v${versions.desktop}.

   -- NVIDIA OpenShell Maintainers <openshell@nvidia.com>  $(date -uR -d @${toString desktop.lastModified})
  EOF
  ${import ../nix/cargo-sources.nix { inherit desktop versions; }}
  cp -r ${runtimeArtifacts} $out/runtime
  cp -r ${runtimeArtifacts.embed} $out/embed
  cp ${./build.sh} $out/build.sh
''
