# SPDX-License-Identifier: Apache-2.0
#
# The Docker build context of the gateway image: the Dockerfile, the Desktop
# and OpenShell sources, the gateway configuration and the sandbox binary.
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
  cp -r ${desktop.inputs.openshell} $out/openshell
  mkdir $out/runtime
  cp ${runtimeArtifacts}/openshell-sandbox $out/runtime/openshell-sandbox
''
