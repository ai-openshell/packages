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

## Integration tests

The integration tests run in a virtual machine started by
[tmachine](https://github.com/ai-openshell/openshell/tree/main/tests/tmachine),
which comes from the `openshell` flake input. They need Linux with KVM.

Boot the Ubuntu machine and check that it can install snaps:

```sh
nix run .#tmachine -- test ubuntu none boot
```

The three arguments are an environment, an installer and a test suite, all
defined in `tests/tmachine/config.nix`:

- An **environment** is a machine and the playbooks that set it up. `ubuntu` is
  Ubuntu 24.04 with snapd ready.
- An **installer** installs what is under test. `none` installs nothing.
- A **test suite** is the playbooks that run the checks. `boot` queries snapd.

The playbooks are in `tests/tmachine/playbooks`, and the Ansible configuration
they share is in `tests/tmachine/ansible`.

### Caching

tmachine runs the setup playbooks of an environment once, and keeps the
resulting disk in `~/.cache/tmachine/disks/setup`. Later runs boot from that
disk. Print the key that names the disk:

```sh
nix run .#tmachine -- layer-key ubuntu
```

The key changes, and the setup runs again, when one of these changes:

- the Ubuntu image
- a setup playbook of the environment
- a file in `tests/tmachine/ansible`

A change to a test suite playbook does not change the key. Keep test playbooks
out of `tests/tmachine/ansible`, because tmachine hashes that whole directory.

The Ubuntu image and the tmachine binary are downloaded from OpenShell's binary
cache, which `flake.nix` configures. The image has to come from the cache: Nix
would otherwise build it by booting the image once, and each build has other
contents and so another key.

### CI

`.github/workflows/integration.yml` runs the test on every pull request. It
installs Nix with the Determinate Nix action, which also gives the runner
access to KVM, and it stores the setup disk in the GitHub Actions cache under
the key above.
