# SPDX-License-Identifier: Apache-2.0
let
  # Persistent user-owned XDG roots shared by the CLI, the TUI and the user
  # gateway. Snapd provides the ephemeral XDG_RUNTIME_DIR.
  userDirs = {
    XDG_CONFIG_HOME = "$SNAP_USER_COMMON/.config";
    XDG_DATA_HOME = "$SNAP_USER_COMMON/.local/share";
    XDG_STATE_HOME = "$SNAP_USER_COMMON/.local/state";
  };
  clientPlugs = [
    "home"
    "network"
    "system-observe"
  ];
  gateway = {
    command = "bin/openshell-gateway-wrapper";
    daemon = "simple";
    install-mode = "disable";
    # Snapd would otherwise restart the gateway during a refresh, which kills
    # active sandbox sessions.
    refresh-mode = "endure";
    plugs = [
      "docker"
      "log-observe"
      "network"
      "network-bind"
      "system-observe"
    ];
  };
in
{
  openshell = {
    command = "bin/openshell";
    environment = userDirs;
    plugs = clientPlugs;
  };

  term = {
    command = "bin/openshell term";
    desktop = "meta/gui/term.desktop";
    environment = userDirs;
    plugs = clientPlugs;
  };

  prover = {
    command = "bin/openshell-prover";
    aliases = [ "openshell-prover" ];
    plugs = [ "home" ];
  };

  # Runs as root, for installations upgraded from the former system service.
  # A nonempty OPENSHELL_GATEWAY_CONFIG takes precedence over gateway.toml.
  system-gateway = gateway // {
    daemon-scope = "system";
    environment = {
      XDG_DATA_HOME = "$SNAP_COMMON";
      OPENSHELL_SNAP_CONFIG_FILE = "$SNAP_COMMON/gateway.toml";
      OPENSHELL_DB_URL = "sqlite:$SNAP_COMMON/gateway.db?mode=rwc";
      OPENSHELL_LOCAL_TLS_DIR = "$SNAP_COMMON/tls";
    };
  };

  user-gateway = gateway // {
    daemon-scope = "user";
    environment = userDirs;
  };
}
