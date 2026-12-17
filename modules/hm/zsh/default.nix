{ pkgs, lib, ... }:
let
  omz = "${pkgs.oh-my-zsh}/share/oh-my-zsh/";
  z-rupa = pkgs.fetchFromGitHub {
    owner = "ghostbuster91";
    repo = "z";
    rev = "b82ac78a2d4457d2ca09973332638f123f065fd1";
    hash = "sha256-4jMHh1GVRdFNjUjiPH94vewbfLcah7Agu153zjVNE14=";
  };
  z-fz = pkgs.fetchFromGitHub {
    owner = "ghostbuster91";
    repo = "fz";
    rev = "7b4e215f5887b24e1ef725ffdb89f3479e913875";
    hash = "sha256-H+E4Eh7ms8NRQ+JHkj3ynne/pg7MWXOTYVp5baI58aM=";
  };
  zsh-autopair = pkgs.fetchFromGitHub {
    owner = "hlissner";
    repo = "zsh-autopair";
    rev = "396c38a7468458ba29011f2ad4112e4fd35f78e6";
    hash = "sha256-PXHxPxFeoYXYMOC29YQKDdMnqTO0toyA7eJTSCV6PGE=";
  };

in
{
  # disabled due to: https://github.com/nix-community/impermanence/issues/184
  # home.persistence."/persist/home/kghost/" = {
  #   directories = [
  #     ".zsh_history" # History
  #   ];
  #   allowOther = true;
  # };
  programs.starship = import ./starship.nix {
    inherit lib;
  };
  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;
    enableVteIntegration = true;
    defaultKeymap = "emacs";
    plugins = [
      {
        name = "fzf-tab";
        src = "${pkgs.zsh-fzf-tab}/share/fzf-tab";
      }
      {
        name = "zsh-you-should-use";
        src = pkgs.zsh-you-should-use;
        file = "share/zsh/plugins/you-should-use/you-should-use.plugin.zsh";
      }
      {
        name = "zsh-nix-shell";
        src = pkgs.zsh-nix-shell;
        file = "share/zsh-nix-shell/nix-shell.plugin.zsh";
      }
      {
        name = "omz-ssh-agent";
        src = omz;
        file = "plugins/ssh-agent/ssh-agent.plugin.zsh";
      }
      {
        name = "omz-common-aliases";
        src = omz;
        file = "plugins/common-aliases/common-aliases.plugin.zsh";
      }
      {
        name = "omz-git";
        src = omz;
        file = "plugins/git/git.plugin.zsh";
      }
      {
        name = "omz-extract";
        src = omz;
        file = "plugins/extract/extract.plugin.zsh";
      }
      {
        name = "zsh-forgit";
        src = pkgs.zsh-forgit;
        file = "share/zsh/zsh-forgit/forgit.plugin.zsh";
      }
      {
        name = "omz-tmux";
        src = omz;
        file = "plugins/tmux/tmux.plugin.zsh";
      }
      {
        name = "z-rupa";
        src = z-rupa;
        file = "z.sh";
      }
      {
        name = "z-fz";
        src = z-fz;
        file = "fz.plugin.zsh";
      }
      {
        name = "zsh-autopair";
        src = zsh-autopair;
        file = "zsh-autopair.plugin.zsh";
      }
    ];
    initContent = lib.mkMerge [
      # Ahead of everything else in .zshrc, including the mkBefore (500) below.
      (lib.mkOrder 100 ''
        # zsh itself only reads .zshrc when interactive. Coding agents source it
        # by hand from a non-interactive shell to copy the aliases and functions,
        # and then hang on `rm -i`/`cp -i`; give them nothing. The direnv
        # environment is inherited from the launching shell, so it is unaffected.
        [[ -o interactive ]] || return 0
      '')
      (lib.mkOrder 550 ''
        # fix delete key
        bindkey "^[[3~" delete-char

        # turn off beeping
        unsetopt BEEP

        # ctrl-d drop stash entry
        setopt HIST_IGNORE_ALL_DUPS
        autoload -U edit-command-line

        # Emacs style
        zle -N edit-command-line
        bindkey '^xe' edit-command-line
        bindkey '^x^e' edit-command-line

        autoload -U select-word-style
        select-word-style bash
      '')
      (lib.mkOrder 1000 ''
        # forgit overrides the omz-git aliases with its own fzf functions, which
        # have no completion registered, so TAB falls back to files. Tell zsh
        # which git command each alias ultimately runs. Must run after compinit.
        compdef _git gsw=git-switch
        compdef _git gcb=git-switch
        compdef _git gco=git-checkout
        compdef _git gbd=git-branch
      '')
      (lib.mkBefore ''
        export FORGIT_STASH_FZF_OPTS="--bind='ctrl-d:reload(${pkgs.git}/bin/git stash drop $(cut -d: -f1 <<<{}) 1>/dev/null && ${pkgs.git}/bin/git stash list)'"
        export FZF_CTRL_T_COMMAND="${pkgs.fd}/bin/fd -I --type file"
        export FZF_CTRL_T_OPTS="--ansi --preview '${pkgs.bat}/bin/bat --style=numbers --color=always --line-range :500 {}'"
        export FZF_DEFAULT_COMMAND="${pkgs.fd}/bin/fd --type f --hidden --exclude .git --exclude node_modules --exclude '*.class'";
      '')
      (lib.mkAfter ''
        # OSC 133 shell integration for Iskra. Must run after `eval "$(starship init zsh)"`
        # (added by Home Manager at default priority 1000). Covers hosts reached over
        # ssh; where iskra is installed, its NixOS module has already loaded the full
        # plugin from /etc/zshrc and a second set of hooks would mark prompts twice.
        if (( ! ''${+_ISKRA_ZSH_LOADED} )); then
        _iskra_precmd() {
          local rc=$?
          if (( _iskra_cmd_running )); then
            printf '\e]133;D;%s\a' "$rc"
            _iskra_cmd_running=0
          fi
          printf '\e]133;A\a'
        }
        _iskra_preexec() {
          _iskra_cmd_running=1
          printf '\e]133;C\a'
        }
        precmd_functions+=(_iskra_precmd)
        preexec_functions+=(_iskra_preexec)
        fi
      '')
    ];
    history = { extended = true; };
    shellAliases = {
      lsd = "${pkgs.eza}/bin/exa --long --header --git --all";
    };
  };
}
