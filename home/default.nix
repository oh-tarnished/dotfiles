{
  lib,
  username,
  homeDirectory,
  ...
}:
{
  imports = [
    ./packages.nix
    ./shell.nix
    ./theme.nix
    ./git.nix
    ./ssh.nix
    ./apps.nix
    ./desktop.nix
  ];

  home = {
    username = lib.mkDefault username;
    homeDirectory = lib.mkDefault homeDirectory;
    # Do not change: it records the release this config was first written for.
    stateVersion = "26.05";
  };

  programs.home-manager.enable = true;
}
