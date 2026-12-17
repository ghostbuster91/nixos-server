{ pkgs, username, inputs, ... }:
{
  imports = [ inputs.nixvirt.nixosModules.default ];

  environment.systemPackages = [ pkgs.qemu_kvm pkgs.virt-manager pkgs.passt ];

  virtualisation.libvirtd = {
    enable = true;
    qemu = {
      package = pkgs.qemu_kvm;
      runAsRoot = false;
      swtpm.enable = true;
      # ubuntu-vpn renders its virtio-gpu (virgl) on the host's NVIDIA card.
      # The proprietary EGL/GBM stack talks to the /dev/nvidia* nodes, not only
      # to the DRM render node libvirt allows on its own — without them QEMU
      # dies at startup with "egl: eglInitialize failed: EGL_NOT_INITIALIZED".
      # The first entries are libvirt's defaults (setting the list replaces
      # them); `namespaces = []` is the NixOS default for this option.
      verbatimConfig = ''
        namespaces = []
        cgroup_device_acl = [
          "/dev/null", "/dev/full", "/dev/zero",
          "/dev/random", "/dev/urandom",
          "/dev/ptmx", "/dev/userfaultfd",
          "/dev/nvidiactl", "/dev/nvidia0", "/dev/nvidia-modeset",
          "/dev/nvidia-uvm", "/dev/nvidia-uvm-tools"
        ]
      '';
    };
  };

  # Declarative libvirt domains (NixVirt). The ubuntu-vpn domain definition
  # lives in ./ubuntu-vpn.xml and is (re)defined on every activation, so a ZFS
  # rollback of the (impermanent) root can no longer lose it. The backing disk
  # is on the persisted /data/local dataset (see disko-config.nix).
  virtualisation.libvirt = {
    enable = true;
    connections."qemu:///system".domains = [
      {
        definition = ./ubuntu-vpn.xml;
        active = true;
      }
    ];
  };

  users.users.${username}.extraGroups = [ "libvirtd" "kvm" ];

  environment.persistence."/local".directories = [
    "/var/lib/libvirt"
  ];

  # libvirt autostarts the SPICE-enabled guest at boot. QEMU's SPICE listen
  # uses getaddrinfo() with AI_ADDRCONFIG, which returns EAI_ADDRFAMILY until a
  # routable IPv4 exists (loopback doesn't count) — so the guest fails to launch
  # if libvirtd starts before NetworkManager has configured the NIC. Gate it.
  systemd.services.libvirtd = {
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
  };

}
