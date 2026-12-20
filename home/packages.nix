# Command-line tools installed on every machine, macOS and Linux alike.
# Names are nixpkgs attributes (search: https://search.nixos.org/packages).
# A tool that does not exist for a machine's CPU/OS is skipped, not an error.
{
  pkgs,
  lib,
  desktop,
  nvidia,
  ...
}:
let
  everywhere = [
    # shell and everyday tools
    "git"
    "git-lfs"
    "gh"
    "curl"
    "wget"
    "jq"
    "yq-go"
    "tree"
    "htop"
    "btop"
    "watch"
    "vim"
    "tmux"
    "just"
    "shellcheck"
    "mkcert"
    "rclone"

    # modern replacements for the classic Unix tools
    "ripgrep" # grep
    "fd" # find
    "bat" # cat
    "eza" # ls
    "fzf" # fuzzy finder
    "delta" # git diffs
    "difftastic" # diffs that understand syntax
    "dust" # du
    "duf" # df
    "procs" # ps
    "bottom" # top
    "sd" # sed
    "xh" # curl for APIs
    "jless" # JSON viewer
    "tealdeer" # tldr: short man pages
    "hyperfine" # benchmarks
    "tokei" # count lines of code
    "gping" # ping with a graph
    "yazi" # file manager
    "lazygit"
    "lazydocker"
    "atuin" # shell history search

    # documents and media
    "pandoc"
    "imagemagick"
    "ffmpeg"
    "transmission_4"

    # containers, cloud and infrastructure
    "dive"
    "ctop"
    "kubectl"
    "kubernetes-helm"
    "cloudflared"
    "act"
    "slsa-verifier"
    "livekit-cli"
    "postgresql_18"
    "redis"

    # languages and build tools
    "go"
    "gopls"
    "golangci-lint"
    "rustup"
    "nodejs"
    "pnpm"
    "bun"
    "python3"
    "uv"
    "cmake"
    "bazelisk"
    "bazel-buildtools"

    # APIs and protocols
    "buf"
    "protobuf"
    "protoc-gen-go"
    "grpcurl"
  ];

  # On macOS these come with the system or from Homebrew casks (darwin/Brewfile).
  linuxOnly = [
    "openssh"
    "claude-code"
  ];

  # Graphical apps, Linux desktops only (on macOS they are casks in
  # darwin/Brewfile). Spotify exists for x86-64 only and is skipped on ARM.
  linuxDesktop = [
    "ghostty"
    "vscode"
    "firefox"
    "obsidian"
    "vlc"
    "spotify"
  ];

  fonts = [
    "jetbrains-mono"
    "geist-font"
    "nerd-fonts.symbols-only"
  ];

  resolve =
    name:
    lib.attrByPath (lib.splitString "." name)
      (throw "home/packages.nix: nixpkgs has no package named '${name}'")
      pkgs;
  available = p: lib.meta.availableOn pkgs.stdenv.hostPlatform p;
  pick = names: lib.filter available (map resolve names);
in
{
  home.packages =
    pick everywhere
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux (pick (linuxOnly ++ fonts))
    ++ lib.optionals (pkgs.stdenv.hostPlatform.isLinux && desktop) (pick linuxDesktop);

  # Linux: make the fonts above visible. macOS gets them in darwin/default.nix.
  fonts.fontconfig.enable = pkgs.stdenv.hostPlatform.isLinux;

  # Linux distros other than NixOS: lets Nix-installed programs find the
  # system's certificates, locales and app menus.
  targets.genericLinux.enable = pkgs.stdenv.hostPlatform.isLinux;

  # Lets Nix-installed graphical apps use the machine's GPU drivers.
  # Needs one root step per machine, which bootstrap.sh runs.
  targets.genericLinux.gpu = {
    enable = pkgs.stdenv.hostPlatform.isLinux && desktop;
    # NVIDIA only: the Nix side must be the exact driver version the system
    # runs. scripts/gpu-setup.sh finds it and bootstrap.sh passes it in.
    nvidia = lib.mkIf (nvidia != null) {
      enable = true;
      inherit (nvidia) version sha256;
    };
  };
}
