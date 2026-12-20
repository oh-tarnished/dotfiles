{
  pkgs,
  lib,
  homeDirectory,
  ...
}:
{
  home.sessionVariables = {
    EDITOR = "vim";
    # Man pages with colour, through bat.
    MANPAGER = "sh -c 'col -bx | bat -l man -p'";
    MANROFFOPT = "-c";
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
      share = true;
      extended = true;
      ignoreDups = true;
      ignoreSpace = true;
      expireDuplicatesFirst = true;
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

      # fzf-tab: Tab completion becomes a fuzzy picker with previews.
      source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
      zstyle ':completion:*' menu no
      zstyle ':completion:*:descriptions' format '[%d]'
      zstyle ':completion:*:git-checkout:*' sort false
      zstyle ':fzf-tab:*' use-fzf-default-opts yes
      zstyle ':fzf-tab:*' switch-group '<' '>'
      zstyle ':fzf-tab:complete:(cd|z|__zoxide_z):*' fzf-preview 'eza -1 --color=always --icons=auto $realpath'
      zstyle ':fzf-tab:complete:(bat|cat|vim|code):*' fzf-preview 'bat --color=always --line-range :100 $realpath 2>/dev/null || eza -1 --color=always $realpath'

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
    # Ctrl-R belongs to atuin (below).
    historyWidget.command = "";
    changeDirWidget.command = "fd --type d --hidden --exclude .git";
  };

  programs.bat.enable = true;

  # atuin: Ctrl-R opens a searchable history with folder, time and exit code.
  # The Up arrow keeps its normal behaviour. Nothing is synced anywhere.
  programs.atuin = {
    enable = true;
    flags = [ "--disable-up-arrow" ];
    settings = {
      style = "compact";
      inline_height = 20;
      enter_accept = false;
      auto_sync = false;
      update_check = false;
    };
  };

  # yazi: "y" opens the file manager and leaves you in the folder you end in.
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    shellWrapperName = "y";
  };

  # tldr pages that keep themselves up to date.
  programs.tealdeer = {
    enable = true;
    settings.updates.auto_update = true;
  };

  # direnv: per-project environments, including Nix dev shells.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
