# macOS system configuration (nix-darwin).
{
  pkgs,
  username,
  identity,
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

  # The Mac apps in darwin/Brewfile are installed by bootstrap.sh after this
  # configuration is applied, not from here: one app that fails to install
  # must not stop the system settings and the home folder from being applied.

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
