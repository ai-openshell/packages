# SPDX-License-Identifier: Apache-2.0
{ version }:
{
  name = "openshell";
  title = "OpenShell";
  inherit version;
  summary = "Safe, sandboxed runtimes for autonomous AI agents";
  description = builtins.readFile ./description.txt;

  base = "core24";
  grade = "stable";
  confinement = "strict";
  # The system :docker slot was added in snapd 2.76. Snapd 2.77 allows
  # connecting it by hand for a locally built snap.
  assumes = [ "snapd2.76" ];
  license = "Apache-2.0";
  website = "https://docs.nvidia.com/openshell/latest/index.html";
  source-code = "https://github.com/ai-openshell/openshell";
  issues = "https://github.com/ai-openshell/openshell/issues";
  contact = "https://github.com/ai-openshell/openshell/security/policy";

  platforms = {
    amd64 = {
      build-on = [ "amd64" ];
      build-for = [ "amd64" ];
    };
    arm64 = {
      build-on = [ "arm64" ];
      build-for = [ "arm64" ];
    };
  };

  apps = import ./apps.nix;
  parts = import ./parts.nix { inherit version; };
}
