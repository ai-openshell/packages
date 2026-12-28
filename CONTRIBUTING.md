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

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/):
  `<type>(<scope>): <description>`.
- Sign off every commit (`git commit --signoff`) for the [Developer Certificate
  of Origin](https://developercertificate.org/).
- Every change goes through a pull request with an approval from a code owner
  who did not push last.

## Desktop and OpenShell versions

Desktop pins OpenShell and sandbox-kernels. To update all three, change the Desktop release tag in `flake.nix`
and run `nix flake update desktop` and `nix run .#update`. Commit the layer
digests in `openshell-runtime-artifacts/pins.json` with `flake.lock` in the same pull request.

The Desktop Pin Bump workflow checks every six hours. Run it manually on `main` to request
a specific tag. Set the Actions variable `APP_CLIENT_ID` to the client ID of a GitHub App
installed on Packages with Contents and Pull requests write access. Configure its OIDC
trust for `.github/workflows/desktop-bump.yml` on `main`.
