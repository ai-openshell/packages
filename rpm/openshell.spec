# SPDX-License-Identifier: Apache-2.0

# The release build has no debug information to split into a package.
%global debug_package %{nil}

Name:           openshell
Version:        @version@
Release:        1%{?dist}
Summary:        Safe, sandboxed runtimes for autonomous AI agents
License:        Apache-2.0
URL:            https://github.com/ai-openshell/desktop

ExclusiveArch:  x86_64 aarch64

BuildRequires:  cargo
BuildRequires:  cmake
BuildRequires:  gcc
# The z3 crate links against libstdc++.
BuildRequires:  gcc-c++
BuildRequires:  pkgconf-pkg-config
BuildRequires:  python3
BuildRequires:  rust >= 1.95
BuildRequires:  systemd-rpm-macros
BuildRequires:  z3-devel >= 4.13.3

Requires:       e2fsprogs >= 1.43
Requires:       openssh-clients
Recommends:     (podman or moby-engine or docker-ce)
Obsoletes:      openshell-gateway < %{version}-%{release}

%description
OpenShell launches and manages policy-enforced AI agent sandboxes. This
package installs the openshell CLI and the openshelld gateway with the
Docker, Podman and VM compute drivers and a per-user systemd unit.

To start the gateway, run `systemctl --user enable --now openshelld`.

%build
export CARGO_TARGET_DIR="$PWD/target"
export OPENSHELL_IMAGE_TAG="$OPENSHELL_GIT_VERSION"
export OPENSHELL_VM_RUNTIME_COMPRESSED_DIR="$PWD/embed"
cargo build --release --locked --manifest-path desktop/Cargo.toml \
    -p openshell-desktop --bin openshelld \
    --no-default-features \
    --features defaults-without-telemetry
cargo build --release --locked --manifest-path openshell/Cargo.toml \
    -p openshell-cli --bin openshell

%install
install -Dpm 0755 target/release/openshell %{buildroot}%{_bindir}/openshell
install -Dpm 0755 target/release/openshelld %{buildroot}%{_bindir}/openshelld
install -Dpm 0755 openshell-migrate %{buildroot}%{_bindir}/openshell-migrate
install -Dpm 0644 gateway.toml %{buildroot}%{_sysconfdir}/openshell/gateway.toml
install -Dpm 0755 runtime/openshell-sandbox %{buildroot}/usr/lib/openshell/openshell-sandbox
install -Dpm 0644 runtime/vm-kernel %{buildroot}/usr/lib/openshell/vm-kernel
install -Dpm 0644 openshelld.service %{buildroot}%{_userunitdir}/openshelld.service

%check
%{buildroot}%{_bindir}/openshell --version | grep -F " ${OPENSHELL_GIT_VERSION:?}"
%{buildroot}%{_bindir}/openshelld --version | grep -F " ${OPENSHELL_GIT_VERSION:?}"

%post
%systemd_user_post openshelld.service
if [ -f %{_userunitdir}/openshell-gateway.service ]; then
    echo 'If you used openshell-gateway, run openshell-migrate as your normal user, then enable and start openshelld with systemctl --user.'
fi

%preun
%systemd_user_preun openshelld.service

%postun
%systemd_user_postun_with_restart openshelld.service

%files
%license openshell/LICENSE
%{_bindir}/openshell
%{_bindir}/openshelld
%{_bindir}/openshell-migrate
%dir %{_sysconfdir}/openshell
%config(noreplace) %{_sysconfdir}/openshell/gateway.toml
/usr/lib/openshell
%{_userunitdir}/openshelld.service

%changelog
* @date@ NVIDIA OpenShell Maintainers <openshell@nvidia.com> - @version@-1
- Package OpenShell Desktop.
