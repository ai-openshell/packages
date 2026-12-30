# SPDX-License-Identifier: Apache-2.0
#
# The source tree that `dpkg-buildpackage` builds the package from: the Debian
# packaging, the Desktop source, the runtime and the container build script.
{
  desktop,
  desktopVersion,
  lib,
  runCommand,
  runtimeArtifacts,
}:
let
  # Debian sorts '~pre' before the corresponding release.
  version = lib.replaceStrings [ "-" ] [ "~" ] desktopVersion;
in
runCommand "openshell-deb-project" { } ''
  mkdir $out
  cp -r ${./debian} $out/debian
  chmod u+w $out/debian
  cat >$out/debian/changelog <<EOF
  openshell (${version}-1) unstable; urgency=medium

    * Package OpenShell Desktop v${desktopVersion}.

   -- NVIDIA OpenShell Maintainers <openshell@nvidia.com>  $(date -uR -d @${toString desktop.lastModified})
  EOF
  cp -r ${desktop} $out/desktop
  cp -r ${runtimeArtifacts} $out/runtime
  cp -r ${runtimeArtifacts.embed} $out/embed
  cp ${../nix/cargo-cache.sh} $out/cargo-cache.sh
  cp ${./build.sh} $out/build.sh
''
