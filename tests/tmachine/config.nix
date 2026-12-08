# SPDX-License-Identifier: Apache-2.0
{ images }:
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
      name = "snap";
      use_galaxy = false;
      playbooks = [ "${./playbooks/snap.yaml}" ];
      inputs.openshell_snap = "artifacts/openshell.snap";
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
