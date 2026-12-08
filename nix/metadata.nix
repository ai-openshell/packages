# SPDX-License-Identifier: Apache-2.0
#
# Describes a fetched source: where it came from and which release it is.
{ lock }:
name: source:
let
  node = lock.nodes.${name};
  rev = source.rev or null;
  # The lock only describes the source when the input was not overridden.
  tag = if rev == node.locked.rev then node.original.ref or null else null;
  version = if tag == null then null else builtins.head (builtins.match "v?(.*)" tag);
in
{
  inherit rev tag version;
  inherit (source) narHash;
  url = "https://github.com/${node.locked.owner}/${node.locked.repo}";
}
