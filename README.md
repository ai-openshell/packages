<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the Desktop
release tag in `flake.nix` and run the following commands.

```sh
nix flake update desktop
nix run .#update-vm-runtime
```

The updater resolves Quay's sandbox and supervisor images by OpenShell
release tag and the kernel by its Linux LTS version. Commit the resulting
layer digests in `vm-runtime/pins.json` with `flake.lock`.

## VM runtime

Build the guest kernel, sandbox executable and compressed copies of the
supervisor and static `umoci` with `nix build .#vm-runtime`.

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
