# SPDX-License-Identifier: Apache-2.0

{ inputs, ... }:
{
  imports = [ inputs.openshell.flakeModules.tmachine ];

  perSystem =
    { pkgs, system, ... }:
    let
      inherit (inputs.openshell.lib.${system}.tmachine) bases tmachineLib;
      inherit (tmachineLib) homeDirs;
      # Package smoke tests use the default sandbox image and don't stage
      # OpenShell's Python E2E workload archive.
      smokeBase = base: base // { images = [ ]; };
      # The install hook and package installer run in the same boot. Set group
      # membership before the user's systemd manager starts openshelld.
      driver = name: group: {
        name = "packages-${name}";
        dirs = homeDirs "home/tmachine/.config/openshell/gateway.d";
        files = [
          {
            path = "usr/lib/sysusers.d/tmachine-${group}.conf";
            content = "m tmachine ${group}\n";
          }
          {
            path = "home/tmachine/.config/openshell/gateway.d/10-driver.toml";
            uid = 1000;
            gid = 1000;
            mode = "0600";
            content = ''
              [openshell]
              version = 2

              [openshell.gateway]
              compute_driver = "${name}"
            '';
          }
        ];
      };
      vm = driver "vm" "kvm";
    in
    {
      tmachine = pkgs.lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        environments = {
          ubuntu.base = "ubuntu";
          fedora.base = "fedora";
          ubuntu-docker.base = smokeBase bases.ubuntu-docker-rootful;
          fedora-podman.base = smokeBase bases.fedora-podman-rootless;
          ubuntu-podman = {
            base = "ubuntu";
            install.playbooks = [ "${./playbooks/podman.yaml}" ];
          };
          fedora-docker = {
            base = "fedora";
            features = [ (driver "docker" "docker") ];
            install.playbooks = [ "${./playbooks/fedora-docker.yaml}" ];
          };
          ubuntu-vm = {
            base = "ubuntu";
            features = [ vm ];
          };
          fedora-vm = {
            base = "fedora";
            features = [ vm ];
          };
        };
        installers = [
          "none"
          {
            name = "deb";
            playbooks = [ "${./playbooks/deb.yaml}" ];
            inputs.openshell_deb = "openshell.deb";
          }
          {
            name = "rpm";
            playbooks = [ "${./playbooks/rpm.yaml}" ];
            inputs.openshell_rpm = "openshell.rpm";
          }
          # The gateway image tests install a package only for its CLI, then run
          # the gateway from the image.
          {
            name = "image-docker";
            playbooks = [
              "${./playbooks/cli-deb.yaml}"
              "${./playbooks/image-docker.yaml}"
            ];
            inputs = {
              openshell_deb = "openshell.deb";
              gateway_image = "gateway-image.tar";
            };
          }
          {
            name = "image-podman";
            playbooks = [
              "${./playbooks/cli-deb.yaml}"
              "${./playbooks/image-podman.yaml}"
            ];
            inputs = {
              openshell_deb = "openshell.deb";
              gateway_image = "gateway-image.tar";
            };
          }
          {
            name = "image-podman-rpm";
            playbooks = [
              "${./playbooks/cli-rpm.yaml}"
              "${./playbooks/image-podman.yaml}"
            ];
            inputs = {
              openshell_rpm = "openshell.rpm";
              gateway_image = "gateway-image.tar";
            };
          }
        ];
        testsuites = [
          "boot"
          {
            name = "smoke";
            playbooks = [ "${./playbooks/smoke.yaml}" ];
            vars.container_engine = "docker";
          }
          {
            name = "smoke-podman";
            playbooks = [ "${./playbooks/smoke.yaml}" ];
            vars.container_engine = "podman";
          }
          {
            name = "smoke-vm";
            playbooks = [ "${./playbooks/smoke.yaml}" ];
            vars.vm_kernel_version = inputs.desktop.packages.${system}.vm-kernel.version;
          }
        ];
      };
    };
}
