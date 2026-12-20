{
  pkgs,
  lib,
  homeDirectory,
  ...
}:
{
  home.sessionVariables = {
    EDITOR = "vim";
  };

  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/go/bin"
    "$HOME/.cargo/bin"
    "$HOME/.bun/bin"
    "$HOME/.foundry/bin"
    "$HOME/.docker/bin"
  ];

  programs.zsh = {
    enable = true;
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    history = {
      size = 50000;
      save = 50000;
      path = "${homeDirectory}/.zsh_history";
    };

    oh-my-zsh = {
      enable = true;
      plugins = [
        "git"
        "history"
        "fzf"
        "gcloud"
        "gh"
        "aws"
        "tmux"
        "1password"
        "git-auto-fetch"
        "jsontools"
        "web-search"
      ]
      ++ lib.optional pkgs.stdenv.hostPlatform.isDarwin "macos";
    };

    shellAliases = {
      cd = "z";
      ls = "eza -a --group-directories-first --icons=auto";
      ll = "ls -l --git";
      la = "ls";
      cat = "bat --paging=never";
      ".." = "cd ..";
      "..." = "cd ../..";
      e = "exit";
      a = "atuin search --interactive";
      ah = "atuin search --filter-mode host";
      lg = "lazygit";
      c = "clear";
      t = "tree";
      h = "btop";
      cdm = "cd ~/Projects/machanigroup";
      cdp = "cd ~/Projects/personal";
      dk = "docker";
      dkc = "docker compose";
      dkps = "docker ps";
      gtree = "logtree";
      portk = "killport";
    };

    initContent = ''
      # Homebrew (macOS): put brew and its apps on PATH.
      if [[ -x /opt/homebrew/bin/brew ]]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [[ -x /usr/local/bin/brew ]]; then
        eval "$(/usr/local/bin/brew shellenv)"
      fi

      source ${../config/zsh/functions.zsh}
      source ${../config/zsh/devclean.zsh}

      # Machine-specific settings that should not be in the repo.
      [[ -f ~/.zshrc.local ]] && source ~/.zshrc.local
    '';
  };

  programs.starship = {
    enable = true;
    settings = builtins.fromTOML (builtins.readFile ../config/starship.toml);
  };

  programs.zoxide.enable = true;

  # fzf: search with fd (respects .gitignore), preview with bat.
  programs.fzf = {
    enable = true;
    defaultCommand = "fd --type f --hidden --exclude .git";
    fileWidget = {
      command = "fd --type f --hidden --exclude .git";
      options = [ "--preview 'bat --color=always --line-range :200 {}'" ];
    };
    changeDirWidget.command = "fd --type d --hidden --exclude .git";
  };

  programs.bat.enable = true;

  # direnv: per-project environments, including Nix dev shells.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
