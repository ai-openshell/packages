<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Sources

The upstream sources are pinned as inputs in `flake.nix`, and `flake.lock`
records the commit and content hash of each one.

Print the commit and hash of every source:

```sh
nix eval --json .#metadata
```

Fetch a source and print its path in the Nix store:

```sh
nix eval --raw .#sources.openshell
```

Use another source for one command, such as a local checkout or another tag:

```sh
nix eval --json .#metadata --override-input openshell path:../openshell
nix eval --json .#metadata --override-input openshell github:ai-openshell/openshell/v0.1.12-pre.5
```

The tag of a source is the `ref` of its input in `flake.lock`:

```sh
jq -r .nodes.openshell.original.ref flake.lock
```

To move to a new release, change the tag in the input's `url` in `flake.nix`,
then update the lock:

```sh
nix flake update openshell
```

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```
