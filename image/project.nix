# SPDX-License-Identifier: Apache-2.0
#
# The Docker build context of the gateway image: the Dockerfile, the Desktop
# and OpenShell sources (Desktop with the SELinux control socket patch), the
# gateway configuration and the sandbox binary.
{
  desktop,
  runCommand,
  runtimeArtifacts,
}:
runCommand "openshell-image-project" { } ''
  mkdir $out
  cp ${./Dockerfile} $out/Dockerfile
  cp ${./gateway.toml} $out/gateway.toml
  cp -r ${desktop} $out/desktop
  # Fedora confines the workload and checks both the socket file and its
  # listener, so the shared supervisor's control socket needs SELinux labels. This
  # is the RPM's patch, and it does nothing on hosts without SELinux.
  chmod -R u+w $out/desktop
  patch -d "$out/desktop" -p1 --fuzz=0 < ${../rpm/selinux-control-socket.patch}
  cp -r ${desktop.inputs.openshell} $out/openshell
  mkdir $out/runtime
  cp ${runtimeArtifacts}/openshell-sandbox $out/runtime/openshell-sandbox
''
