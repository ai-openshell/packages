# SPDX-License-Identifier: Apache-2.0
#
# Assemble the rpmbuild tree with the same runtime and user service as the deb.
{
  desktop,
  desktopVersion,
  lib,
  runCommand,
  runtimeArtifacts,
}:
let
  # RPM sorts '~pre' before the corresponding release.
  version = lib.replaceStrings [ "-" ] [ "~" ] desktopVersion;
in
runCommand "openshell-rpm-project" { } ''
  mkdir $out
  substitute ${./openshell.spec} $out/openshell.spec \
    --replace-fail @version@ ${version} \
    --replace-fail @date@ "$(date -u -d @${toString desktop.lastModified} '+%a %b %d %Y')"
  cp -r ${desktop} $out/desktop
  # Fedora confines the workload and checks both the socket file and its listener.
  chmod -R u+w $out/desktop
  patch -d "$out/desktop" -p1 --fuzz=0 < ${./selinux-control-socket.patch}
  cp -r ${desktop.inputs.openshell} $out/openshell
  cp -r ${runtimeArtifacts} $out/runtime
  cp -r ${runtimeArtifacts.embed} $out/embed
  cp ${../deb/debian/gateway.toml} $out/gateway.toml
  cp ${../deb/debian/openshell-migrate} $out/openshell-migrate
  cp ${../deb/debian/openshell.openshelld.user.service} $out/openshelld.service
  cp ${./build.sh} $out/build.sh
''
