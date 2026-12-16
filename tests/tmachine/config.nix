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
