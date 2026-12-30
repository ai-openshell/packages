# SPDX-License-Identifier: Apache-2.0
#
# The Docker build context of the gateway image: the Dockerfile, the Desktop
# and OpenShell sources (Desktop with the SELinux detection patch), the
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
  # Fedora confines the workload, so Desktop labels the shared supervisor's control
  # socket. It detects SELinux from /sys/fs/selinux/enforce, and that left the socket
  # unlabelled when the gateway ran in a container on Fedora. The patch reads the
  # process label instead. Drop it once Desktop detects SELinux in a container.
  chmod -R u+w $out/desktop
  patch -d "$out/desktop" -p1 --fuzz=0 < ${./selinux-detect.patch}
  cp -r ${desktop.inputs.openshell} $out/openshell
  mkdir $out/runtime
  cp ${runtimeArtifacts}/openshell-sandbox $out/runtime/openshell-sandbox
''
