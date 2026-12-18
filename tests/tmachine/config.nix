# SPDX-License-Identifier: Apache-2.0
{ images, kernelVersion }:
{
  machines = [
    {
      name = "ubuntu";
      base_image = "${images.ubuntu}";
    }
    {
      name = "fedora";
      base_image = "${images.fedora}";
    }
  ];

  environments = [
    {
      name = "ubuntu";
      machine = "ubuntu";
      setup = {
        use_galaxy = false;
        playbooks = [ "${./playbooks/ubuntu.yaml}" ];
      };
    }
    {
      name = "ubuntu-vm";
      machine = "ubuntu";
      setup = {
        use_galaxy = false;
        playbooks = [
          "${./playbooks/ubuntu.yaml}"
          "${./playbooks/vm.yaml}"
        ];
      };
    }
    {
      name = "ubuntu-docker";
      machine = "ubuntu";
      setup = {
        use_galaxy = false;
        playbooks = [
          "${./playbooks/ubuntu.yaml}"
          "${./playbooks/docker.yaml}"
        ];
      };
    }
    {
      name = "ubuntu-podman";
      machine = "ubuntu";
      setup = {
        use_galaxy = false;
        playbooks = [
          "${./playbooks/ubuntu.yaml}"
          "${./playbooks/podman.yaml}"
        ];
      };
    }
    {
      name = "fedora";
      machine = "fedora";
      setup = {
        use_galaxy = false;
        playbooks = [ ];
      };
    }
    {
      name = "fedora-docker";
      machine = "fedora";
      setup = {
        use_galaxy = false;
        playbooks = [ "${./playbooks/fedora-docker.yaml}" ];
      };
    }
    {
      name = "fedora-podman";
      machine = "fedora";
      setup = {
        use_galaxy = false;
        playbooks = [
          "${./playbooks/boot.yaml}"
          "${./playbooks/fedora-podman.yaml}"
        ];
      };
    }
    {
      name = "fedora-vm";
      machine = "fedora";
      setup = {
        use_galaxy = false;
        playbooks = [
          "${./playbooks/boot.yaml}"
          "${./playbooks/vm.yaml}"
        ];
      };
    }
  ];

  installers = [
    {
      name = "none";
      use_galaxy = false;
      playbooks = [ ];
      inputs = { };
    }
    {
      name = "deb";
      use_galaxy = false;
      playbooks = [ "${./playbooks/deb.yaml}" ];
      inputs = {
        openshell_deb = "artifacts/openshell.deb";
      };
    }
    {
      name = "rpm";
      use_galaxy = false;
      playbooks = [ "${./playbooks/rpm.yaml}" ];
      inputs = {
        openshell_rpm = "artifacts/openshell.rpm";
      };
    }
    {
      name = "image-docker";
      use_galaxy = false;
      playbooks = [
        "${./playbooks/cli-deb.yaml}"
        "${./playbooks/image-docker.yaml}"
      ];
      inputs = {
        openshell_deb = "artifacts/openshell.deb";
        gateway_image = "artifacts/gateway-image.tar";
      };
    }
    {
      name = "image-podman";
      use_galaxy = false;
      playbooks = [
        "${./playbooks/cli-deb.yaml}"
        "${./playbooks/image-podman.yaml}"
      ];
      inputs = {
        openshell_deb = "artifacts/openshell.deb";
        gateway_image = "artifacts/gateway-image.tar";
      };
    }
    {
      name = "image-podman-rpm";
      use_galaxy = false;
      playbooks = [
        "${./playbooks/cli-rpm.yaml}"
        "${./playbooks/image-podman.yaml}"
      ];
      inputs = {
        openshell_rpm = "artifacts/openshell.rpm";
        gateway_image = "artifacts/gateway-image.tar";
      };
    }
  ];

  testsuites = [
    {
      name = "boot";
      playbooks = [ "${./playbooks/boot.yaml}" ];
      inputs = { };
    }
    {
      name = "smoke";
      playbooks = [ "${./playbooks/smoke.yaml}" ];
      inputs.container_engine = "docker";
    }
    {
      name = "smoke-podman";
      playbooks = [ "${./playbooks/smoke.yaml}" ];
      inputs.container_engine = "podman";
    }
    {
      name = "smoke-vm";
      playbooks = [ "${./playbooks/smoke.yaml}" ];
      inputs.vm_kernel_version = "${kernelVersion}";
    }
  ];
}
