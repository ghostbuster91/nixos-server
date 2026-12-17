{ inputs, username, pkgs, pkgs-unstable, ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";
  imports =
    [
      ./backup.nix
      ./custom.nix
      ./desktop.nix
      ./vm.nix
      ./attic-pusher.nix
      # ./whisper.nix
      # ./comfyui.nix
      # ./ollama.nix
      ./stirling.nix
      ./paperless.nix
      ./calibre.nix
      ./forgejo.nix
      ./readeck.nix
      ./healthlog.nix
      ./gramps.nix
      ./ha-mcp.nix
      ./mealie.nix
      inputs.disko.nixosModules.default
      (import ./disko-config.nix {
        # by-id paths pin disko (and the derived boot.loader.grub.devices) to the
        # physical disks regardless of nvmeX enumeration order. The first disk is
        # the bootable one (BIOS boot + ESP + rpool1); the second holds dpool.
        disks = [
          "/dev/disk/by-id/nvme-Samsung_SSD_970_EVO_250GB_S465NX1KA26549R"
          "/dev/disk/by-id/nvme-Samsung_SSD_970_EVO_Plus_500GB_S4EVNM0TC11955W"
        ];
      })
      ./impermanence.nix
      ./nvidia.nix
      ./topology.nix
      inputs.impermanence.nixosModules.impermanence
      inputs.home-manager.nixosModules.home-manager
      inputs.agenix.nixosModules.default
      inputs.self.nixosModules.topology
      inputs.self.nixosModules.android
      inputs.self.nixosModules.ssh
      inputs.self.nixosModules.nix
      # Offload aarch64 builds to malina5 (the homelab's only aarch64 remote
      # builder). Mirrors surfer and the focus machine in ../dot-files.
      inputs.self.nixosModules.rpi-builder
      inputs.self.nixosModules.logs-alloy
      inputs.self.nixosModules.logs-loki
      inputs.self.nixosModules.grafana
      inputs.self.nixosModules.prometheus-server
      inputs.self.nixosModules.prometheus-client
      inputs.self.nixosModules.smartctl
      inputs.self.nixosModules.attic-watch-store
      inputs.self.nixosModules.nix-remote-builder
      {
        services.nix-remote-builder = {
          enable = true;
          authorizedKeys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHCRRt2uAKj46yJ61AjOJSFSXGzleSxbLsjr5f32F9Z/ root@focus"
          ];
        };
      }
      inputs.self.nixosModules.impermanence
      inputs.self.nixosModules.system-user
      inputs.nix-index-database.nixosModules.nix-index
      inputs.nixos-facter-modules.nixosModules.facter
      {
        config.facter.reportPath =
          if builtins.pathExists ./facter.json then
            ./facter.json
          else
            throw "Have you forgotten to run nixos-anywhere with `--generate-hardware-config nixos-facter ./facter.json`?";
      }
      inputs.self.nixosModules.backup
      inputs.self.nixosModules.meta
      inputs.self.nixosModules.attic-cache
      inputs.self.nixosModules.proxy
      inputs.self.nixosModules.oauth2
      inputs.self.nixosModules.oauth2-proxy
      inputs.self.nixosModules.zfs
    ];

  # The oauth2 login portal is hosted on thunder (oauth2.<domain> resolves
  # there). beast still runs oauth2-proxy to validate its own protected vhosts
  # (comfyui, chat) via local auth_request, but must not serve a dormant portal.
  meta.oauth2-proxy.servePortal = false;

  # Opt out of the impermanence-based zsh history persistence on beast (desktop).
  homelab.impermanence.persistZshHistory = false;

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    users.${username} = {
      imports = [
        inputs.self.homeModules.base
        inputs.self.homeModules.zsh
        inputs.self.homeModules.git
        inputs.self.homeModules.nvim
        inputs.self.homeModules.nvim-mcp
        inputs.self.homeModules.claudecode
        inputs.self.homeModules.iskra
        # Fallback for when iskra misbehaves: alacritty autostarts tmux.
        inputs.self.homeModules.tmux
        inputs.self.homeModules.alacritty
      ];

      # Desktop-only tooling: beast is the only host anything is developed on.
      # cellar prints the public API of a JVM dependency, so an agent can look
      # a signature up instead of guessing it (see the input in flake.nix).
      # Common CLI workhorses for agents and interactive work (jq & curl come
      # from system-user.nix; ripgrep & fd come from homeModules.base).
      home.packages = [
        inputs.cellar.packages.${pkgs.stdenv.hostPlatform.system}.default
        pkgs.gh
        pkgs.python3
        pkgs.unzip
      ];
    };
    extraSpecialArgs = { inherit username inputs pkgs-unstable; };
  };
}
