# SPDX-License-Identifier: Apache-2.0
{ images, cliArchive }:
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
        openshell_cli_archive = "${cliArchive}";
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
      inputs = { };
    }
  ];
}
