# SPDX-License-Identifier: Apache-2.0
#
# The Homebrew formula for the release tarball. The URL points at the GitHub
# release the tarball is uploaded to, and the checksum comes from the tarball
# itself.
{
  lib,
  runCommand,
  tarball,
  version,
}:
let
  repo = "https://github.com/ai-openshell/packages";
  # The same release layout as install.sh: a tag for each stable version and
  # one rolling prerelease.
  download =
    if lib.hasInfix "-" version then
      "prereleases"
    else if builtins.match "[0-9]+[.][0-9]+[.][0-9]+" version != null then
      "v${version}"
    else
      throw "Unexpected version ${version}";
in
runCommand "openshell.rb" { } ''
  sha256=$(sha256sum ${tarball} | cut -d' ' -f1)
  substitute ${./openshell.rb.in} $out \
    --subst-var-by url ${repo}/releases/download/${download}/${tarball.name} \
    --subst-var-by version ${version} \
    --subst-var-by sha256 "$sha256"
''
