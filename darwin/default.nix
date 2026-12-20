# macOS system configuration (nix-darwin).
{
  pkgs,
  username,
  identity,
  skipBrew,
  ...
}:
{
  imports = [
    ./defaults.nix
  ];

  # Nix itself is installed and kept up to date by the Determinate installer
  # (see bootstrap.sh), so nix-darwin must not manage it.
  nix.enable = false;

  system.primaryUser = username;
  users.users.${username} = {
    name = username;
    home = "/Users/${username}";
  };

  # Do not change: it records the nix-darwin release this was first written for.
  system.stateVersion = 6;

  programs.zsh.enable = true;
  time.timeZone = identity.timeZone;

  fonts.packages = [
    pkgs.jetbrains-mono
    pkgs.geist-font
    pkgs.nerd-fonts.symbols-only
  ];

  # Apps and the macOS-only command-line tools: edit darwin/Brewfile.
  # "none" means a package you remove from the Brewfile is not uninstalled
  # for you; change to "uninstall" or "zap" to make the Brewfile the full truth.
  homebrew = {
    enable = !skipBrew;
    onActivation = {
      autoUpdate = true;
      upgrade = false;
      cleanup = "none";
    };
    extraConfig = builtins.readFile ./Brewfile;
  };

  networking.applicationFirewall.enable = true;

  # Approve sudo with Touch ID instead of typing the password.
  security.pam.services.sudo_local.touchIdAuth = true;

  # Display sleep: 60 min on battery, 120 min on power. High Power mode on
  # power, on Macs that have it.
  system.activationScripts.postActivation.text = ''
    /usr/bin/pmset -b displaysleep 60 || true
    /usr/bin/pmset -c displaysleep 120 || true
    /usr/bin/pmset -c powermode 2 2>/dev/null || true
  '';
}
