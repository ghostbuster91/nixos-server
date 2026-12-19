---
name: topology-diagrams
description: How this repo's nix-topology diagrams are built and extended - the three layers (fleet, per-host, per-service), opting a host in, network propagation and renderer gotchas. Use when editing any topology.nix, adding a host or service to the diagram, or debugging main.svg / network.svg.
---

# Topology diagrams (nix-topology)

`nix build .#topology.x86_64-linux.config.output` renders two SVGs: `main.svg`
(physical view — cards per host with their interfaces and services) and
`network.svg` (network-centric view — who sits on which network). The diagrams
are build artifacts; nothing is committed.

Most of the content is **extracted automatically** from each host's NixOS
config: interfaces from `systemd.network` / `networking.interfaces`, and
services from nix-topology's own extractor (nginx with its vhost→upstream map,
grafana, forgejo, paperless, kanidm, headscale, vaultwarden, mosquitto,
home-assistant, …). Three layers add what no extractor can see:

| Layer | File | Holds |
|---|---|---|
| Fleet-wide | `topology.nix` (repo root) | the `internet` + `funbox` + `slzb-06` nodes, the physical cabling, the `home` network (its addresses are read back out of `config.nixosConfigurations.surfer.config.homelab.lan` — they are secrets, see the Secrets section of `AGENTS.md`) |
| Per host | `hosts/<arch>/<host>/topology.nix` | `hardware.info`, interfaces the extractors miss, address formatting |
| Per service | the service's own `.nix` file | `topology.self.services.<id>` for services nix-topology has no extractor for (unbound, atticd, hostapd, and the `info` URLs on home-assistant / zigbee2mqtt) |

Opt a host in by importing `inputs.self.nixosModules.topology`
(`modules/nixos/topology.nix`) — **not** `inputs.nix-topology.nixosModules.default`
directly. That module pulls in the upstream NixOS module *and* declares the
host's `tailscale0` interface from `homelab.<host>.vlan.ip`, which no extractor
can derive (headscale hands the address out at runtime). A host that doesn't
import it simply doesn't appear on the diagram — that's how decommissioned
deckard is kept out.

Things worth knowing when you touch this:

- **Network membership propagates along connections**, so a host usually needs
  no `network = …` of its own: `home` flows from `funbox.lan1` through the cable
  to `beast.eno1` etc. Propagation is *directional* — see surfer's
  `topology.nix`, where `br-lan` has to share towards the hostapd BSSes because
  networkd never declares that bridge membership.
- **The tailnet is a full mesh**, so its edges are hidden in the physical view
  (`renderer.hidePhysicalConnections`) and anchored on thunder (the headscale
  host), which is also where `topology.networks.tailnet` is defined.
- **The renderer collapses an interface's address list onto one line.** Several
  addresses on one interface run together — thunder's `topology.nix` works
  around it with an explicit `addressFormatter` and by dropping the link-local
  v6 address.
- **Interface labels are stacked at fixed spacing**, so a node with many
  interfaces (surfer: br-lan + 4× lan + wan + 4× BSS) crowds its labels in
  `network.svg`. Keep per-interface `addresses` short; put detail on the
  service card instead (surfer's SSIDs live on its `hostapd` service).

Adding a host: import the module, add a `topology.nix` next to its
`default.nix`, and add its cable to the `funbox` node in the root `topology.nix`.
Adding a service: usually nothing — check whether it shows up first.
