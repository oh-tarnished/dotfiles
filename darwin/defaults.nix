# macOS settings, copied from the machine this repo was written on
# (macOS 27, December 2026). Anything not listed keeps the macOS default.
{ identity, ... }:
{
  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      KeyRepeat = 2;
      InitialKeyRepeat = 15;
      NSAutomaticCapitalizationEnabled = true;
      NSAutomaticPeriodSubstitutionEnabled = true;
      "com.apple.trackpad.forceClick" = true;
      "com.apple.springing.enabled" = true;
      "com.apple.springing.delay" = 0.5;
    };

    dock = {
      tilesize = 96;
      largesize = 96;
      magnification = true;
      minimize-to-application = true;
      show-recents = false;
      # Bottom-right hot corner: 1 = off.
      wvous-br-corner = 1;
      persistent-apps = [
        "/Applications/Notion Calendar.app"
        "/Applications/Dia.app"
        "/Applications/Spark Desktop.app"
        "/Applications/Ghostty.app"
        "/Applications/Visual Studio Code.app"
      ];
      persistent-others = [ ];
    };

    trackpad = {
      Clicking = false;
      TrackpadRightClick = true;
      TrackpadThreeFingerDrag = false;
    };

    loginwindow = {
      GuestEnabled = false;
      LoginwindowText = identity.loginWindowText;
    };

    # Settings nix-darwin has no named option for.
    CustomUserPreferences = {
      NSGlobalDomain = {
        AppleIconAppearanceTheme = "RegularDark";
        AppleMiniaturizeOnDoubleClick = false;
        AppleLanguages = [ "en-IN" ];
        AppleLocale = "en_IN";
        NSGlassTintAmount = 1;
      };

      "com.apple.finder" = {
        # List view, grouped by kind, new windows open the home folder.
        FXPreferredViewStyle = "Nlsv";
        FXPreferredSearchViewStyle = "Nlsv";
        FXPreferredGroupBy = "Kind";
        FXArrangeGroupViewBy = "Name";
        NewWindowTarget = "PfAF";
        ShowExternalHardDrivesOnDesktop = true;
        ShowHardDrivesOnDesktop = false;
        ShowRemovableMediaOnDesktop = true;
        ShowSidebar = true;
      };

      "com.apple.WindowManager" = {
        AppWindowGroupingBehavior = true;
        AutoHide = false;
        EnableStandardClickToShowDesktop = false;
        EnableTiledWindowMargins = false;
        HideDesktop = true;
        StageManagerHideWidgets = false;
        StandardHideWidgets = false;
      };

      "com.apple.menuextra.clock" = {
        ShowAMPM = true;
        ShowDate = 0;
        ShowDayOfWeek = true;
        ShowSeconds = true;
      };

      # Keyboard shortcuts. Notably: Spotlight's Cmd+Space is off, so Raycast
      # can use it.
      "com.apple.symbolichotkeys".AppleSymbolicHotKeys = builtins.fromJSON (
        builtins.readFile ../config/macos/symbolichotkeys.json
      );
    };
  };
}
