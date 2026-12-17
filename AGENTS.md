<!-- SPDX-License-Identifier: Apache-2.0 -->

# Agent Instructions

The OpenShell Debian and RPM packages and the `openshelld` gateway image. See
[CONTRIBUTING.md](CONTRIBUTING.md) for tasks and how the packages are built and tested, and
[README.md](README.md) for installation.

## Commands

- `nix fmt` formats Nix, YAML and the other files treefmt covers.
- `nix flake check` checks formatting and the flake.
- `nix run .#deb` and `nix run .#rpm` build the packages into `artifacts/` (the Debian build needs
  Docker).
- `nix build .#macos .#macos-formula` builds the macOS tarball and Homebrew formula on Apple silicon.
- `nix run .#tmachine -- test <guest> <package> <test>` runs the integration tests; they need
  Linux with KVM.

## Code conventions

- To update Desktop and the OpenShell sources, change the Desktop release tag in `flake.nix` and run
  `nix flake update desktop` and `nix run .#update-runtime-artifacts`. Commit
  `openshell-runtime-artifacts/pins.json` with `flake.lock`.
- Packaging for each format lives in its own directory (`deb/`, `rpm/`, `macos/`, `image/`); shared
  version logic is in `nix/versions.nix`.
- Every Markdown, YAML and Nix file carries the SPDX license header; CI checks it.

## Commits

- Use Conventional Commits and sign off every commit (`--signoff`).
- Never mention Claude or any AI agent in commits, pull request descriptions, or issues (no author
  attribution, no Co-Authored-By, no "Generated with" footers).
