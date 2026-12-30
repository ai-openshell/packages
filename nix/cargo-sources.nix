# SPDX-License-Identifier: Apache-2.0

{ desktop, versions }:
let
  inherit (desktop.inputs) openshell;
  repo = "https://github.com/ai-openshell/openshell";
  gitPackage = "version = \"0.0.0\"\nsource = \"git+${repo}#${openshell.rev}\"";

  # Match upstream's workspace stamp and keep the lockfile in sync for --locked.
  stamp = workspace: version: ''
    substituteInPlace $out/${workspace}/Cargo.toml \
      --replace-fail 'version = "0.0.0"' 'version = "${version}"'
    sed -i '/^name = "openshell-/{
      n
      s/^version = "0\.0\.0"$/version = "${version}"/
    }' $out/${workspace}/Cargo.lock
  '';
in
''
  cp -r ${desktop} $out/desktop
  cp -r ${openshell} $out/openshell
  chmod u+w $out/{desktop,openshell}

  # Build Desktop's Git dependencies and the CLI from one stamped workspace.
  # Only convert lock entries at the exact revision supplied by the flake.
  sed -i -E 's|^(openshell-[a-z0-9-]+) = \{ git = "${repo}"|\1 = { path = "../openshell/crates/\1"|' \
    $out/desktop/Cargo.toml
  substituteInPlace $out/desktop/Cargo.lock \
    --replace-fail '${gitPackage}' 'version = "${versions.openshell}"'
  if grep -F 'source = "git+${repo}' $out/desktop/Cargo.lock; then
    echo "Expected OpenShell revision ${openshell.rev} in Desktop's Cargo.lock" >&2
    exit 1
  fi

  ${stamp "desktop" versions.desktop}
  ${stamp "openshell" versions.openshell}
''
