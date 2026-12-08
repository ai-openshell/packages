# SPDX-License-Identifier: Apache-2.0
{ ubuntuImage }:
{
  machines = [
    {
      name = "ubuntu";
      base_image = "${ubuntuImage}";
    }
  ];

  environments = [
    {
      name = "ubuntu";
      machine = "ubuntu";
      setup = {
        use_galaxy = false;
        playbooks = [ "${./playbooks/snapd.yaml}" ];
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
  ];

  testsuites = [
    {
      name = "boot";
      playbooks = [ "${./playbooks/boot.yaml}" ];
      inputs = { };
    }
  ];
}
