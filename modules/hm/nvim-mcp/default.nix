{ pkgs, lib, inputs, ... }:
# Bridges Claude Code and a running Neovim: the plugin opens a per-repo RPC
# socket, the Rust MCP server connects to it and exposes LSP diagnostics,
# hover and code actions as MCP tools.
#
# Opt-in per host (it builds the Rust server from source) — see beast.
let
  server = inputs.nvim-mcp.packages.${pkgs.stdenv.hostPlatform.system}.default;

  plugin = pkgs.vimUtils.buildVimPlugin {
    pname = "nvim-mcp";
    version = inputs.nvim-mcp.shortRev or "unstable";
    src = inputs.nvim-mcp;
  };
in
{
  programs.neovim.plugins = [
    {
      inherit plugin;
      type = "lua";
      config = ''
        -- Every setup() call registers another socket for the same git root,
        -- which makes `--connect auto` pick an editor that is about to exit.
        ${builtins.readFile ../lib/transient-nvim.lua}
        if not _G.ClaudeNvimTransient() then
          require("nvim-mcp").setup({})
          -- Keeps whatever Claude resolves "this line" / "ten fragment" to
          -- visible once focus moves to its pane; see pointer.lua.
          ${builtins.readFile ./pointer.lua}
        end
      '';
    }
  ];

  # The server CLI, for debugging a connection by hand
  # (`nvim-mcp --connect auto --log-level debug`).
  home.packages = [ server ];

  programs.claude-code = {
    enable = true;

    # This module is what puts the `claude` binary on a host, so the package
    # choice lives here rather than in ../iskra, which also sets `enable` but
    # only to stand on its own (`package` is a plain option — defining it twice
    # would be a conflict, not a merge).
    #
    # From numtide/llm-agents.nix instead of nixpkgs: see the input in
    # flake.nix. It tracks upstream daily and wraps the official release
    # binary, so it is both current and the build Anthropic ships.
    package = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;

    # Deliberately no `settings` / `context`: home-manager puts the MCP server
    # in a personal plugin it links at ~/.claude/skills/claude-code-home-manager
    # (manifest name `hm`, so the tools are `mcp__plugin_hm_nvim__*`), next to
    # the skill below — settings.json, CLAUDE.md and the memory dir stay
    # hand-managed as they are today.

    # Teaches Claude that "this line" / "ten fragment" means the cursor or the
    # visual selection in the running Neovim, not something to grep for.
    skills.nvim-cursor-context = ./skills/nvim-cursor-context/SKILL.md;
    mcpServers.nvim = {
      type = "stdio";
      command = lib.getExe server;
      args = [ "--connect" "auto" ];
    };
  };
}
