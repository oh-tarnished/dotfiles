{
  description = "Dotfiles: one flake that rebuilds any macOS or Linux machine";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # One colour theme for every terminal tool.
    catppuccin = {
      url = "github:catppuccin/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      nixpkgs,
      nix-darwin,
      home-manager,
      catppuccin,
      ...
    }:
    let
      inherit (nixpkgs) lib;
      identity = import ./identity.nix;

      # Apple silicon only: nixpkgs dropped Intel Macs (x86_64-darwin) in 26.11.
      darwinSystems = [ "aarch64-darwin" ];
      linuxSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      # The user is taken from the machine, so nothing here is tied to one
      # login name. This is why every command passes --impure.
      # Under sudo (darwin-rebuild) USER is root, so SUDO_USER comes first.
      firstSet = names: lib.findFirst (v: v != "") "" (map builtins.getEnv names);
      username =
        let
          u = firstSet [
            "DOTFILES_USER"
            "SUDO_USER"
            "USER"
          ];
        in
        if u == "" then
          throw "dotfiles: cannot tell who you are. Run ./bootstrap.sh, or pass --impure with USER set."
        else
          u;

      homeFor =
        system:
        let
          envHome = builtins.getEnv "HOME";
        in
        if lib.hasSuffix "darwin" system then
          "/Users/${username}"
        else if envHome != "" && builtins.getEnv "SUDO_USER" == "" then
          envHome
        else if username == "root" then
          "/root"
        else
          "/home/${username}";

      # NVIDIA on Linux: the exact driver version the system runs, found by
      # scripts/gpu-setup.sh. Empty on every other machine.
      nvidia =
        let
          version = builtins.getEnv "DOTFILES_NVIDIA_VERSION";
          sha256 = builtins.getEnv "DOTFILES_NVIDIA_SHA256";
        in
        if version != "" && sha256 != "" then { inherit version sha256; } else null;

      # DOTFILES_SKIP_BREW=1 leaves Homebrew alone (used by CI).
      skipBrew = builtins.getEnv "DOTFILES_SKIP_BREW" == "1";

      argsFor = system: desktop: {
        inherit
          identity
          username
          desktop
          nvidia
          skipBrew
          ;
        homeDirectory = homeFor system;
      };

      mkDarwin =
        system:
        nix-darwin.lib.darwinSystem {
          specialArgs = argsFor system true;
          modules = [
            ./darwin
            home-manager.darwinModules.home-manager
            {
              nixpkgs.hostPlatform = system;
              nixpkgs.config.allowUnfree = true;
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "pre-nix";
                sharedModules = [ catppuccin.homeModules.catppuccin ];
                extraSpecialArgs = argsFor system true;
                users.${username} = import ./home;
              };
            }
          ];
        };

      mkHome =
        system: desktop:
        home-manager.lib.homeManagerConfiguration {
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
            # Needed for the NVIDIA libraries (scripts/gpu-setup.sh).
            config.nvidia.acceptLicense = true;
          };
          extraSpecialArgs = argsFor system desktop;
          modules = [
            ./home
            catppuccin.homeModules.catppuccin
          ];
        };
    in
    {
      # macOS:  darwin-rebuild switch --impure --flake .#aarch64-darwin
      darwinConfigurations = lib.genAttrs darwinSystems mkDarwin;

      # Linux:  home-manager switch --impure --flake .#x86_64-linux[-desktop]
      # "-desktop" adds the GNOME wallpaper, dock and desktop settings.
      homeConfigurations = lib.listToAttrs (
        lib.concatMap (system: [
          (lib.nameValuePair system (mkHome system false))
          (lib.nameValuePair "${system}-desktop" (mkHome system true))
        ]) linuxSystems
      );

      # The pinned home-manager command, used by bootstrap.sh.
      packages = lib.genAttrs (darwinSystems ++ linuxSystems) (system: {
        home-manager = home-manager.packages.${system}.default;
      });
    };
}
