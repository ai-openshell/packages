<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the Desktop
release tag in `flake.nix` and run the following commands.

```sh
nix flake update desktop
nix run .#update-runtime-artifacts
```

The updater resolves Quay's sandbox and supervisor images by OpenShell
release tag and the kernel by its Linux LTS version. Commit the resulting
layer digests in `openshell-runtime-artifacts/pins.json` with `flake.lock`.
The updater runs from any directory in this checkout on Linux and on
Apple silicon Macs.

## Runtime artifacts

On Linux, `nix build '.#openshell-runtime-artifacts^*'` builds both outputs.
The default output contains the sandbox executable for all three drivers
and the VM kernel. The `embed` output contains the compressed supervisor
and static `umoci` that Cargo embeds in the VM driver.

## Formatting

Format the repository, and check that it is formatted:

```sh
nix fmt
nix flake check
```

## Integration tests

Run the integration tests in an Ubuntu or a Fedora virtual machine. This needs
Linux with KVM:

```sh
nix run .#tmachine -- test ubuntu none boot
nix run .#tmachine -- test fedora none boot
```
