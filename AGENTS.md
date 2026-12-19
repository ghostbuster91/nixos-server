# AGENTS.md

Guidance for AI agents (Claude Code, Copilot, Cursor, …) and humans working in
this repository. This is the single canonical instructions file.

## Two repositories, two roles

This repo is **`homelab-config`** — the *source of truth for how the system is
configured* (NixOS modules, host definitions, nginx, oauth2-proxy, Kanidm, Home
Assistant, compose, …). It answers **"how is the system configured?"**

Documentation lives in a **sibling repo**:

```
../homelab-docs
```

It is the *source of knowledge* — Markdown answering **why / how / when / what to
do when**. It is self-describing; browse or `ripgrep` the tree to find the right
page, and follow whatever structure/conventions the repo itself documents.

## Before changing a service

1. **Read the documentation** in `../homelab-docs` for that service (and any
   related architecture/decision notes).
2. **Inspect the configuration** here — the code is authoritative for the current
   state.
3. **If documentation disagrees with configuration, the configuration wins.** The
   docs may be stale; never "fix" working config to match a doc without checking.
4. **Propose a documentation update** when your change makes a doc inaccurate, or
   when you discover something non-obvious that isn't written down.

## Source-of-truth hierarchy

When sources conflict, trust them in this order:

```
homelab-config   (this repo — configuration)
      ↓
homelab-docs     (the "why" and operational knowledge)
```

Configuration always wins.

## Common commands (in-repo)

All workflows assume you're inside the devshell (`nix develop`, or via `direnv` which is wired up through `.envrc`). The devshell sets `NIX_CONFIG` so `nix-plugins` provides the `extraBuiltins.ageImportEncrypted` builtin — without it, `flake.nix` evaluation fails on `meta.nix.age` decryption (you'll be prompted for the age passphrase the first time it runs in a session; results are cached under `/var/tmp/nix-import-encrypted/$UID/`).

Build/eval/format commands you run *here* on the flake:

- Format the tree: `nix fmt` (treefmt runs `nixpkgs-fmt` + `deadnix`; configured in `treefmt.nix`).
- Eval a host without building (cheap check): `nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath`.
- Build a host's toplevel: `nix build .#nixosConfigurations.<host>.config.system.build.toplevel`. Shortcut for deckard: `nix-build-deckard` (devshell command). Hosts are auto-discovered from `hosts/<arch>/<name>/`.
- Build the installer ISO: `nix build .#live-iso`. Flash it to USB (interactive fzf disk picker): `flash-deckard-iso` (devshell command). Boot the USB, then run `sudo install-system` to format with disko and `nixos-install`. The installer is currently wired to deckard's `disko-config.nix`.
- Render the topology diagrams: `nix build .#topology.x86_64-linux.config.output` — the result directory holds `main.svg` (physical view) and `network.svg` (network-centric view). See `.claude/skills/topology-diagrams/SKILL.md`.

**Operational procedures live in the docs' runbooks** (`../homelab-docs/runbooks/`), not here — deploy, roll back, restore from Borg, and edit/rekey secrets each have a page. This file keeps only the flake mechanics an agent needs in-repo.

## Architecture

### Host auto-discovery

`nix/hosts.nix` walks `hosts/`. Each top-level directory is a `system` (e.g. `x86_64-linux`, `aarch64-linux`); each subdirectory under it is a host. The per-system `hosts/<arch>/default.nix` is the host *factory* — it returns `{ name }:` that builds the right kind of system:

- x86_64: `inputs.nixpkgs.lib.nixosSystem` with `pkgs-stable`/`pkgs-unstable` passed as `specialArgs`.
- aarch64 (malina5): `inputs.nixos-raspberrypi.lib.nixosSystemFull` (provides the Pi kernel & firmware).
- aarch64 (surfer): `inputs.nixos-sbc.inputs.nixpkgs.lib.nixosSystem` (Banana Pi R3 SBC board via nixos-sbc).

Both factories pass `nodes = config.nixosConfigurations` so any host can refer to siblings via `nodes.<other-host>`. To add a new host, create `hosts/<arch>/<name>/default.nix` — it's discovered automatically and gets a corresponding `deploy.nodes.<name>` entry.

### How a host is composed

A host `default.nix` (see `hosts/x86_64-linux/deckard/default.nix` for the canonical example — note deckard is decommissioned but its config is kept for reference) does three things:

1. Imports `inputs.self.nixosModules.<feature>` for the features it wants from `modules/nixos/`.
2. Imports host-local files (`hardware-configuration.nix`, `disko-config.nix`, `impermanence.nix`, `topology.nix`, plus any host-specific service files like `linkwarden.nix`, `headscale.nix`, `mattermost.nix`).
3. Sets `config.homelab.hostname = "<name>"` and wires home-manager for the `kghost` user from `inputs.self.homeModules.*`.

The fleet (which hosts exist, roles, build kinds) is single-sourced in the docs — see `../homelab-docs/inventory/hosts.md`; the per-service map (host · domain · port · auth · config) is in `../homelab-docs/services/index.md`. Don't restate them here. (deckard is decommissioned but its `hosts/x86_64-linux/deckard/` config is kept as the canonical reference example.)

### Topology diagrams (nix-topology)

Before touching any `topology.nix` or the diagram build, read
`.claude/skills/topology-diagrams/SKILL.md` — the three layers, the opt-in module,
network propagation and the renderer gotchas. (Claude Code loads it on demand as
the `topology-diagrams` skill.)

### Adding a new web service (runbook)

Follow `.claude/skills/add-web-service/SKILL.md` — service file, nginx vhost, DNS,
auth, secrets, storage, Dashy tile, verify. (Claude Code loads it on demand as the
`add-web-service` skill.) If the service adds a new `/persist` directory, its first
activation needs a reboot — see "First deploy of a *new* persisted directory" below.

### Secrets and `homelab.*` options

`modules/nixos/meta.nix` declares the `homelab.*` option tree (hostname, `ext-domain`, `sec-domain`, `vpnCidr`, per-host VLAN IPs, VPS interfaces, and the home LAN under `homelab.lan.*`). The *values* live in `secrets/meta.nix.age` and are read at flake-eval time via the custom `extraBuiltins.ageImportEncrypted` from `nix/extra-builtins.nix` (which calls `nix/age-decrypt-and-cache.sh`). This is why the devshell is required — outside it, the builtin is missing and `meta.nix` throws.

**No IP address of the home network belongs in git.** `homelab.lan.cidrv4`, `homelab.lan.gateway.ip` (the FunBox) and `homelab.lan.devices.<name>.ip` cover it; `devices` is a free-form attrset, so adding a device is a `meta.nix.age` edit with no option change. Consumers today: the topology diagram, `modules/nixos/zigbee2mqtt.nix` (SLZB-06 coordinator), `modules/nixos/mosquitto.nix` (ampio bridge), `hosts/aarch64-linux/surfer/funbox-metrics.nix` (FunBox API) and thunder's headscale ACL (rendered from `headscale-policy.hujson` with `pkgs.replaceVars`). The one address deliberately left in git is thunder's `172.31.1.1` default gateway — that is Hetzner's, identical for every VPS, and says nothing about this fleet.

Editing `meta.nix.age` non-interactively: `agenix` forces `EDITOR=cp /dev/stdin` when stdin is not a TTY, so pipe the whole new file in (`agenix -d meta.nix.age | <transform> | agenix -e meta.nix.age`) rather than trying to set the `EDITOR` variable.

Other agenix secrets are referenced through `config.age.secrets.<name>.path` inside individual modules (e.g. `modules/nixos/backup.nix`, `modules/nixos/proxy.nix`). Recipients per file are in `secrets/secrets.nix`; the master identity is `~/.ssh/id_ed25519`.

### Impermanence, backup & binary cache

The *conceptual* model — impermanence (`/persist` backed up, `/state` not, root rolled back to blank each boot), the ZFS-snapshot → BorgBase backup convention (no per-app jobs), and the attic binary cache — is single-sourced in the docs: `../homelab-docs/architecture/overview.md` (with the restore procedure in `../homelab-docs/runbooks/restore-from-borg.md`). Only the in-repo config hooks belong here:

- Impermanence: `modules/nixos/impermanence.nix`; declare kept paths with `environment.persistence."/persist".directories`. `zfs-diff` (system command) surfaces files that survived a reboot but aren't declared.
- Backup: `modules/nixos/backup.nix` snapshots `rpool1/safe/persist` (beast also `dpool/safe/persist`); per-host set `backup.name` and `backup.repoId` (defaults: daily, keep 3 daily / 2 weekly / 3 monthly).
- Cache: `malina5` runs `atticd`; `malina5` + `beast` run `attic-watch-store` to auto-push to `malina5:system`. atticd data is on `/state` (not backed up — losing it means re-pushing NARs and rotating the pubkey in `flake.nix`). `nix-remote-builder` on `malina5` accepts aarch64 builds from `root@focus`.

#### First deploy of a *new* persisted directory needs a reboot (not a live switch)

Adding a new `environment.persistence."/persist".directories` entry creates a new bind mount (e.g. `var-lib-<svc>.mount`, `/persist/var/lib/<svc>` → `/var/lib/<svc>`). That mount only establishes cleanly at **boot** — impermanence mounts it `Before=local-fs.target` (before `systemd-tmpfiles-setup` and before the service), so tmpfiles creates the service's subdirs *inside* the mount and the unit starts against a populated `/persist`.

On a **live `nixos-rebuild switch` / `deploy`**, the brand-new mount races: systemd starts the service before the mount has finished mounting, and `RequiresMountsFor` does **not** gate it (when `/var/lib/<svc>` isn't yet a mountpoint the dependency resolves to `/`, not the new bind mount). tmpfiles then writes the skeleton to the ephemeral root fs, and any unit that sandboxes on the new path (`ReadWritePaths=`, `StateDirectory=`) dies at namespace setup with `226/NAMESPACE … No such file or directory`. This is the "boot vs. live switch" race already documented in `hosts/x86_64-linux/beast/paperless.nix`.

With **deploy-rs this is fatal**: `autoRollback`/`magicRollback` see the failed unit and roll the whole generation back, so the mount is torn down before you can reboot — the deploy can never converge. `nix/deployment.nix` sets both to `true` for **every** host with no per-host override, so there is no exception — use one of the two routes below on every host. Two ways through, for the first activation only:

- **Preferred — stage then boot** (no live switch runs at all):
  ```
  nixos-rebuild boot --flake .#<H> --target-host <H> --use-remote-sudo
  ssh <H> sudo reboot
  ```
- **Or — live switch then reboot** (leaves the new unit failed until the reboot; use plain `nixos-rebuild`, *not* `deploy`, so nothing auto-rolls-back):
  ```
  nixos-rebuild switch --flake .#<H> --target-host <H> --use-remote-sudo   # new unit fails this round — expected
  ssh <H> sudo reboot
  ```

After that one boot the mount persists across subsequent live switches, so ordinary `deploy .#<H>` works from then on — the reboot is a one-time cost of introducing the persist dir, not a per-change requirement. No config change fixes this; it's inherent to adding the mount. (A stray skeleton left on the root fs by a failed switch is harmless — it vanishes on the next boot's root rollback.)

### Home Assistant (`ha-mcp`)

- `ha_config_get_automation` expects the automation's config `id` (`attributes.id` from `ha_get_state`), **not** its `entity_id` (`automation.<slug>`), which fails with `RESOURCE_NOT_FOUND`. For Nix-managed automations, read `modules/nixos/ha/automations.nix` directly.
