<!-- SPDX-License-Identifier: Apache-2.0 -->

# packages
Packages for OpenShell

## Updating a source

Desktop pins the OpenShell source. To update both, change the commit in
`desktop.url` in `flake.nix`, then update the lock:

```sh
nix flake update desktop
nix run .#update-vm-runtime
```

The updater reads the Quay manifests for Desktop's OpenShell revision and
kernel version. Commit `vm-runtime/pins.json` with `flake.lock` when it changes.

## VM runtime

Build the shared guest kernel, compressed sandbox, supervisor and static
`umoci` for the host architecture with `nix build .#vm-runtime`.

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
