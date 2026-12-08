<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

The upstream sources are pinned as inputs in `flake.nix`. To move to a new
release, change the tag in the input's `url`, then update the lock:

```sh
nix flake update openshell
```

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```

## Snap

`snap/` defines the snap in Nix. Build the directory that snapcraft packs,
which holds the generated `snapcraft.yaml` and the pinned sources:

```sh
cp -rL "$(nix build --no-link --print-out-paths .#snap-project)" project
chmod -R u+w project
```

Run `snapcraft pack` in `project`.

## Integration tests

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```

Install a snap and run a sandbox with it. The snap is read from
`artifacts/openshell.snap`:

```sh
nix run .#tmachine -- test ubuntu snap smoke
```
