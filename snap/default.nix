# SPDX-License-Identifier: Apache-2.0
#
# The directory that `snapcraft pack` builds the snap from. The sources are
# links into the Nix store, so copy it with `cp -rL` before building.
{
  desktop,
  formats,
  openshell,
  runCommand,
  version,
}:
let
  snapcraft = (formats.yaml { }).generate "snapcraft.yaml" (
    import ./snapcraft.nix { inherit version; }
  );
in
runCommand "openshell-snap-project" { } ''
  mkdir -p $out/snap $out/sources
  cp ${snapcraft} $out/snap/snapcraft.yaml
  cp -r ${./hooks} $out/snap/hooks
  cp -r ${./local} $out/snap/local
  ln -s ${openshell} $out/sources/openshell
  ln -s ${desktop} $out/sources/desktop
''
