{ pkgs, lib, inputs, ... }:
# The per-user half of iskra, the main terminal + multiplexer: agent status and
# the Neovim bridge. The binaries, desktop entry and zsh integration come from
# upstream's NixOS module (`programs.iskra`, see beast's desktop.nix).
#
# ~/.config/iskra/config.toml is hand-managed on purpose (iskra hot-reloads it),
# and the arrow keys below depend on one line there:
#
#   [keys]
#   passthrough = ["nvim"]
#
# Without it iskra keeps Alt/Ctrl+Arrows for itself and Neovim never sees them.
let
  iskra = inputs.iskra.packages.${pkgs.stdenv.hostPlatform.system};
  shims = "${iskra.iskra}/share/iskra/nvim";

  # Antigravity hooks must answer with a JSON object on stdout. Outside an iskra
  # pane `set-status` fails, which is fine: there is no status to show.
  agyStatus = state: {
    type = "command";
    command = "${iskra.iskra}/bin/iskra set-status ${state} --app agy >/dev/null 2>&1 || true; printf '{}\\n'";
  };
in
{
  # Status, turn and session hooks plus the /iskra:* skills. home-manager links
  # it into ~/.claude/skills/iskra as a personal plugin, so
  # ~/.claude/settings.json stays hand-managed. An attrset, not a list: the
  # attribute name is the directory name.
  programs.claude-code = {
    enable = true;
    plugins.iskra = iskra.claude-plugin;
  };

  # The same working/done status for Antigravity, which iskra ships no plugin for.
  home.file.".gemini/config/hooks.json".source =
    (pkgs.formats.json { }).generate "iskra-agy-hooks.json" {
      iskra-status = {
        PreInvocation = [ (agyStatus "working") ];
        Stop = [ (agyStatus "done") ];
      };
    };

  # Ordered after everything else in init.lua (plugin configs are mkAfter, 1500)
  # because the arrow mappings replace the tmux-aware ones from ../nvim's
  # smart-split.lua. TERM_PROGRAM rather than ISKRA_PANE: a tmux started inside
  # iskra inherits the latter but overrides the former, and there the tmux
  # mappings are the right ones.
  programs.neovim.initLua = lib.mkOrder 2000 ''
    if vim.env.TERM_PROGRAM == "iskra" then
      -- Alt+Arrows move, Ctrl+Arrows resize; past the last split both carry on
      -- into iskra's panes. smart-splits itself has no iskra backend, so the
      -- shim stands in for it instead of hooking into it.
      dofile("${shims}/smart-splits-iskra.lua").setup({
        keys = "arrows",
        integrate_smart_splits = false,
      })

      -- Jump to whatever the agent in this tab just edited. Off until toggled;
      -- files that are already open reload either way.
      dofile("${shims}/iskra-follow.lua").setup({
        enabled = false,
        keymap = "<leader>if",
      })
    end
  '';
}
