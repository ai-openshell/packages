# SPDX-License-Identifier: Apache-2.0
#
# The tmachine configuration: `tmachine test <environment> <installer> <testsuite>`.
#
# Each playbook is its own store path, so editing one playbook does not change
# the path, and so the cached disk, of another.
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
