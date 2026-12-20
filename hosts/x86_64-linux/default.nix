{ inputs, system, lib, config, username, ... }:
# Creates a new nixosSystem with the correct specialArgs, pkgs and name definition
{ name }:
let
  # Hosts already moved to the next NixOS release (see `nixpkgs-next` in
  # flake.nix). For them `nixpkgs`, `nixpkgs-stable` and `home-manager` are
  # swapped for the `-next` inputs, so host files keep importing
  # `inputs.home-manager` unchanged. Inputs that follow `nixpkgs` (disko,
  # agenix, …) stay locked to the current release; only their modules are
  # evaluated against the new one.
  nextReleaseHosts = [ "beast" ];
  hostInputs =
    if builtins.elem name nextReleaseHosts then
      inputs // {
        nixpkgs = inputs.nixpkgs-next;
        nixpkgs-stable = inputs.nixpkgs-next;
        home-manager = inputs.home-manager-next;
      }
    else inputs;

  pkgs-unstable = import hostInputs.nixpkgs-unstable {
    inherit system;
    config.allowUnfree = true;
  };
  pkgs-stable = import hostInputs.nixpkgs-stable {
    inherit system;
    config.allowUnfree = true;
  };
in
(hostInputs.nixpkgs.lib.nixosSystem
{
  specialArgs = {
    # Use the correct instance lib that has our overlays
    inherit (pkgs-stable) lib;
    inherit (config) nodes;
    inherit username pkgs-stable pkgs-unstable;
    inputs = hostInputs;
  };
  modules = [
    ./${name}
  ];
})
