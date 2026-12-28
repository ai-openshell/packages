# syntax=docker/dockerfile:1.4
# SPDX-License-Identifier: Apache-2.0
#
# The gateway image: `openshelld` with the Docker and Podman compute drivers
# linked in. It does not support the VM driver. The build context is the
# directory that image/project.nix assembles.

ARG BUILD_IMAGE=docker.io/library/debian:13@sha256:3cda3ca472ce45507a5109c6a3907093e24d9ae67d55954c9a07a45665dafba2
# Keep the runtime base in step with the OpenShell core gateway image.
ARG GATEWAY_BASE_IMAGE=gcr.io/distroless/cc-debian13:nonroot@sha256:147226966a55b5d45e282d5c504872f2b0abcc2ef2a3a7eba44f8e175f872bdd

FROM ${BUILD_IMAGE} AS build

ARG OPENSHELL_GIT_VERSION
ENV DEBIAN_FRONTEND=noninteractive \
    OPENSHELL_GIT_VERSION=${OPENSHELL_GIT_VERSION}

# Rust comes from backports: Debian 13's own is older than OpenShell needs.
RUN echo 'deb http://deb.debian.org/debian trixie-backports main' \
      >/etc/apt/sources.list.d/backports.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
      ca-certificates cmake g++ make pkgconf python3 \
      rustc/trixie-backports cargo/trixie-backports

WORKDIR /build
COPY desktop desktop
COPY openshell openshell

# Cargo runs one job per CPU unless this is set. Set it to fit a small build VM.
ARG CARGO_BUILD_JOBS

# `cargo build` would download the Git and crates.io dependencies itself, but it
# can wait forever on a stalled Git download. Download them here, where a time
# limit and retries do not also apply to the compilation.
RUN --mount=type=cache,target=/root/.cargo/registry \
    attempts=5; \
    until timeout 60 cargo fetch --locked --manifest-path desktop/Cargo.toml; do \
      attempts=$((attempts - 1)); \
      [ "$attempts" -gt 0 ] || exit 1; \
      echo "Retrying the crate downloads" >&2; \
    done

# Z3 is built from source and linked statically. The VM driver, and with it the
# embedded VM runtime, is left out.
RUN --mount=type=cache,target=/root/.cargo/registry \
    cargo build --release --locked --manifest-path desktop/Cargo.toml \
      ${CARGO_BUILD_JOBS:+--jobs "$CARGO_BUILD_JOBS"} \
      -p openshell-desktop --bin openshelld \
      --no-default-features \
      --features driver-docker,driver-podman,supervisor,openshell-server/vendored-z3

FROM ${GATEWAY_BASE_IMAGE}

WORKDIR /app

COPY --from=build /build/desktop/target/release/openshelld /usr/bin/openshelld
COPY runtime/openshell-sandbox /usr/lib/openshell/openshell-sandbox
COPY gateway.toml /etc/openshell/gateway.toml

USER 1000:1000
EXPOSE 8080

ENTRYPOINT ["/usr/bin/openshelld", "--config", "/etc/openshell/gateway.toml"]
CMD ["--bind-address", "0.0.0.0", "--port", "8080"]
