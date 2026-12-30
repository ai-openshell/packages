<!-- SPDX-License-Identifier: Apache-2.0 -->

# Contributing to the OpenShell packages

## Setup

Use Nix with flakes enabled. The Debian build also needs Docker, and the integration tests need
Linux with KVM.

| Task | What it does |
|------|--------------|
| `nix fmt` | Format the repository |
| `nix flake check` | Check formatting and the flake |
| `nix run .#deb` | Build the Debian package into `artifacts/` |
| `nix run .#rpm` | Build the RPM package into `artifacts/` |
| `nix run .#update` | Refresh the runtime artifact pins |
| `nix run .#tmachine -- test <guest> <package> <test>` | Run an integration test |

The [README](README.md#development) describes the builds, the runtime artifacts and the
integration tests in detail.

## Package build cache

CI reuses downloaded crates and compiled dependencies across builds of the same package
format and architecture. Only pushes to `main` save caches. The builder checks the installed
toolchain and system packages before reusing compiled code and removes both workspaces'
own crates before saving. Every build compiles and packages the OpenShell binaries.

To exercise the cache locally, run `OPENSHELL_CARGO_CACHE=1 nix run .#deb` twice, or use
`.#rpm`. The cache lives in `cargo-target/` under the output directory. Use a separate
output directory for each format.

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/):
  `<type>(<scope>): <description>`.
- Sign off every commit (`git commit --signoff`) for the [Developer Certificate
  of Origin](https://developercertificate.org/).
- Every change goes through a pull request with an approval from a code owner
  who did not push last.

## Desktop and OpenShell versions

To update Desktop, OpenShell and the kernel, change the Desktop tag in `flake.nix`.
Run `nix flake update desktop` and `nix run .#update`, then commit `flake.nix`, `flake.lock`
and `openshell-runtime-artifacts/pins.json` together.
