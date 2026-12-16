# SPDX-License-Identifier: Apache-2.0

{ lib, ... }:
let
  lock = lib.importJSON ../flake.lock;
  root = lock.nodes.${lock.root};
  desktop = lock.nodes.${root.inputs.desktop};
  openshell = lock.nodes.${desktop.inputs.openshell};
in
{
  _module.args.versions = {
    openshell = lib.removePrefix "v" (
      openshell.original.ref or (throw "Desktop must pin an OpenShell release tag for the Quay images")
    );
  };
}
