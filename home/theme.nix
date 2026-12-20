# One colour theme for every terminal tool: bat, delta, fzf, eza, btop, lazygit,
# yazi, atuin and zsh syntax highlighting all follow these three lines.
# Flavours: latte (light), frappe, macchiato, mocha (darkest).
# Ghostty has the same theme built in: see config/ghostty/config.
_: {
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "mocha";
    accent = "mauve";
    # The prompt keeps its own colour names, which follow the terminal theme.
    starship.enable = false;
    # Not used here.
    foliate.enable = false;
  };

  # These only need to be switched on to be themed.
  programs = {
    btop.enable = true;
    lazygit = {
      enable = true;
      # Diffs inside lazygit go through delta; press | for side-by-side.
      settings.git.diffRenderers = [
        { command = "delta --{{colorScheme}} --paging=never"; }
        {
          name = "delta side-by-side";
          command = "delta --{{colorScheme}} --paging=never --side-by-side";
        }
      ];
    };
    eza = {
      enable = true;
      # The ls aliases are in home/shell.nix.
      enableZshIntegration = false;
    };
  };
}
