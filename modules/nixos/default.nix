{
  flake.nixosModules = {
    android = ./android.nix;
    grafana = ./grafana;
    prometheus-server = ./prometheus/server.nix;
    prometheus-client = ./prometheus/client.nix;
    smartctl = ./smartctl.nix;
    logs-loki = ./logs/loki.nix;
    logs-alloy = ./logs/alloy.nix;
    esphome = ./esphome;
    avahi = ./avahi;
    ha = ./ha;
    meta = ./meta.nix;
    zfs = ./zfs.nix;
    zigbee2mqtt = ./zigbee2mqtt.nix;
    mosquitto = ./mosquitto.nix;
    proxy = ./proxy.nix;
    backup = ./backup.nix;
    kanidm = ./kanidm.nix;
    oauth2 = ./oauth2.nix;
    oauth2-proxy = ./oauth2proxy.nix;
    nix = ./nix.nix;
    ssh = ./ssh.nix;
    impermanence = ./impermanence.nix;
    system-user = ./system-user.nix;
    attic-watch-store = ./attic-watch-store.nix;
    attic-cache = ./attic-cache.nix;
    nix-remote-builder = ./nix-remote-builder.nix;
    rpi-builder = ./rpi-builder.nix;
    topology = ./topology.nix;
  };

}
