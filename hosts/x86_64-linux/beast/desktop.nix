{ pkgs, inputs, username, ... }:
{
  # TEMPORARY: turns beast into a physical GNOME dev + chat workstation while the
  # laptop is out for repair. Remove this file + its import from default.nix and
  # reboot to return beast to a headless server. Home data lives in
  # /state/home/<user> and survives that (delete it by hand if you want it gone).

  # GNOME on GDM, autologin at the physical console (NVIDIA driver already wired
  # up in nvidia.nix). If the Wayland session misbehaves with the proprietary
  # driver, force X11 with: services.displayManager.gdm.wayland = false;
  services.xserver.enable = true;

  # Polish diacritics via AltGr. The `pl` layout is plain US QWERTY for ASCII
  # plus AltGr dead-key combos (AltGr+a → ą, +e → ę, +s → ś, +l → ł, +z → ż,
  # +c → ć, +n → ń, +o → ó, +x → ź). GDM/GNOME pick this up as the default
  # input source. (If GNOME already persisted an input source in this home,
  # add "Polish" under Settings → Keyboard → Input Sources once.)
  services.xserver.xkb.layout = "pl";

  services.displayManager.gdm.enable = true;
  services.desktopManager.gnome.enable = true;
  services.displayManager.autoLogin = {
    enable = true;
    user = username;
  };

  # Audio for Slack/Signal voice & video calls.
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  # bitwarden-desktop currently bundles Electron 39, which nixpkgs marks EOL.
  # Accepted for this temporary, VPN-only workstation.
  nixpkgs.config.permittedInsecurePackages = [ "electron-39.8.10" ];

  environment.systemPackages = with pkgs; [
    slack # unfree, covered by nixpkgs.config.allowUnfree in nix.nix
    signal-desktop
    bitwarden-desktop
    # System-tray icons for the chat apps under GNOME; enable once in
    # GNOME "Extensions" after first login.
    gnomeExtensions.appindicator
    firefox
    # claude-code comes from home-manager (modules/hm/nvim-mcp.nix) so it is
    # the wrapper carrying --mcp-config for the nvim MCP server.
    wl-clipboard # wl-copy / wl-paste for CLI ↔ Wayland clipboard
    virt-viewer
  ] ++ (
    let
      antigravity = inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system};
    in
    [
      # Google Antigravity: agentic IDE, see the input in flake.nix.
      antigravity.google-antigravity-ide
      antigravity.google-antigravity-cli
    ]
  );
  # iskra, the main terminal (see the input in flake.nix): GUI, server, CLI,
  # desktop entry and the zsh OSC 133/7 integration. Its `claudeCode.enable` is
  # left off — it wraps nixpkgs' claude-code, which the home-manager `claude`
  # shadows anyway; modules/hm/iskra hands the plugin to that one instead.
  imports = [ inputs.iskra.nixosModules.default ];
  programs.iskra = {
    enable = true;
    defaultTerminal = true;
  };

  # Hex, local voice dictation (see the input in flake.nix). The home-manager
  # module rather than the NixOS one, for its user service: a hold-to-talk
  # listener is only useful if it is already running, so it starts with GNOME's
  # graphical-session.target. On GNOME Wayland the shortcut goes through the
  # GlobalShortcuts portal and the paste through the RemoteDesktop portal, which
  # asks once to allow keyboard control. Models live in ~/.local/share/hex
  # (persisted with the rest of the home); fetch one with `hex model install`.
  home-manager.users.${username} = {
    imports = [ inputs.hex.homeManagerModules.hex ];
    programs.hex = {
      enable = true;
      autostart = true;
    };
  };

  environment.persistence."/state" = {
    # Persistent home, reboot-only (NOT backed up — real work lives in git). The
    # shared impermanence module still persists ~/.local/share/zsh_history to
    # /persist; it simply bind-mounts inside this home.
    directories = [
      {
        directory = "/home/${username}";
        user = username;
        group = "users";
        mode = "0700";
      }
      # BlueZ stores adapter + per-device pairing keys here. Without this it lives
      # on the rolled-back root and every reboot drops all pairings, forcing a
      # re-pair of each external device. Reboot-persistent, re-pairable → /state
      # (not backed up), same category as NetworkManager's system-connections.
      {
        directory = "/var/lib/bluetooth";
        user = "root";
        group = "root";
        mode = "0700";
      }
    ];
  };
}
