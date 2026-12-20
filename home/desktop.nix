# Wallpaper on both systems, and the GNOME dock and desktop settings on Linux.
# The macOS Dock and system settings are in darwin/defaults.nix.
{
  pkgs,
  lib,
  desktop,
  homeDirectory,
  ...
}:
let
  wallpaper = "${homeDirectory}/Pictures/Wallpapers/wallpaper.jpg";
  uint = lib.hm.gvariant.mkUint32;
in
lib.mkIf desktop {
  home.file."Pictures/Wallpapers/wallpaper.jpg".source = ../assets/wallpaper.jpg;

  xdg.configFile."ghostty/config".source = ../config/ghostty/config;

  # macOS: set the wallpaper on every display.
  home.activation.wallpaper = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${pkgs.desktoppr}/bin/desktoppr "${wallpaper}" \
        || run /usr/bin/osascript -e 'tell application "System Events" to tell every desktop to set picture to "${wallpaper}"' \
        || echo "wallpaper: could not set it automatically; choose ${wallpaper} in System Settings"
    ''
  );

  # Linux (GNOME, including Ubuntu's dock). Mirrors the macOS settings.
  dconf.settings = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    "org/gnome/desktop/background" = {
      picture-uri = "file://${wallpaper}";
      picture-uri-dark = "file://${wallpaper}";
      picture-options = "zoom";
    };
    "org/gnome/desktop/screensaver".picture-uri = "file://${wallpaper}";

    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      clock-format = "12h";
      clock-show-weekday = true;
      clock-show-seconds = true;
      clock-show-date = false;
    };

    # Same key repeat as macOS (KeyRepeat 2 = 30 ms, InitialKeyRepeat 15 = 225 ms).
    "org/gnome/desktop/peripherals/keyboard" = {
      repeat = true;
      repeat-interval = uint 30;
      delay = uint 225;
    };
    "org/gnome/desktop/peripherals/touchpad" = {
      tap-to-click = false;
      natural-scroll = true;
    };

    # The dock: same order as the macOS Dock, with Linux stand-ins
    # (Firefox for Dia; Notion Calendar and Spark have no Linux app).
    "org/gnome/shell".favorite-apps = [
      "firefox.desktop"
      "com.mitchellh.ghostty.desktop"
      "code.desktop"
      "org.gnome.Nautilus.desktop"
    ];
    "org/gnome/shell/extensions/dash-to-dock" = {
      dock-position = "BOTTOM";
      dock-fixed = true;
      extend-height = false;
      dash-max-icon-size = 64;
      show-trash = true;
    };
  };
}
