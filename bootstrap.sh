#!/usr/bin/env bash
# Rebuilds a machine from this repo. Works on a freshly wiped Apple-silicon Mac
# or a Linux machine (ARM64 or x86-64), and is safe to run again.
#
#   bash <(curl -fsSL https://setup.oh-tarnished.dev)
#   bash <(curl -fsSL https://raw.githubusercontent.com/oh-tarnished/dotfiles/main/bootstrap.sh)
#
# Options (environment variables):
#   DOTFILES_DIR=path        where to keep the checkout   (default ~/.dotfiles)
#   DOTFILES_REPO=url        repo to clone                (default below)
#   DOTFILES_BRANCH=name     branch to clone              (default: repo default)
#   DOTFILES_DESKTOP=0|1     Linux: force headless/desktop (default: detected)
#   DOTFILES_SKIP_DOCKER=1   Linux: do not install Docker Engine
#   DOTFILES_SKIP_SSH=1      do not offer to create an SSH key
#   DOTFILES_SKIP_GPU=1      Linux: do not install graphics drivers
#   DOTFILES_SKIP_BREW=1     macOS: do not install Homebrew or its packages
#   DOTFILES_SKIP_CLAUDE=1   do not install Claude Code plugins and MCP servers
set -euo pipefail

REPO="${DOTFILES_REPO:-https://github.com/oh-tarnished/dotfiles.git}"
BRANCH="${DOTFILES_BRANCH:-}"

say() { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" > /dev/null 2>&1; }
interactive() { [ -r /dev/tty ] && [ -w /dev/tty ] && (: < /dev/tty) 2> /dev/null; }

# Run as root: directly when we are root, otherwise through sudo.
as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; elif have sudo; then sudo "$@"; else return 1; fi
}

# ---------------------------------------------------------------- 1. detect
case "$(uname -s)" in
  Darwin) os=darwin ;;
  Linux) os=linux ;;
  *) die "unsupported operating system: $(uname -s)" ;;
esac
case "$(uname -m)" in
  arm64 | aarch64) arch=aarch64 ;;
  x86_64 | amd64) arch=x86_64 ;;
  *) die "unsupported CPU: $(uname -m)" ;;
esac
system="$arch-$os"
if [ "$system" = x86_64-darwin ]; then
  die "Intel Macs are not supported: nixpkgs dropped x86_64-darwin in release 26.11."
fi
export DOTFILES_USER="${DOTFILES_USER:-$(id -un)}"
say "Machine: $system, user: $DOTFILES_USER"

# ------------------------------------------------- 2. things Nix cannot give
if [ "$os" = darwin ]; then
  if ! xcode-select -p > /dev/null 2>&1; then
    say "Installing Apple's Command Line Tools"
    marker=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
    touch "$marker"
    clt="$(softwareupdate -l 2> /dev/null | sed -n 's/^.*Label: \(Command Line Tools.*\)$/\1/p' | sort -V | tail -1)"
    if [ -n "$clt" ]; then
      softwareupdate -i "$clt" --verbose || true
    fi
    rm -f "$marker"
    if ! xcode-select -p > /dev/null 2>&1; then
      xcode-select --install > /dev/null 2>&1 || true
      echo "Finish the Command Line Tools install in the window that opened; waiting..."
      until xcode-select -p > /dev/null 2>&1; do sleep 5; done
    fi
  fi
else
  if ! have curl; then
    say "Installing curl"
    if have apt-get; then as_root apt-get update -qq && as_root apt-get install -y -qq curl ca-certificates
    elif have dnf; then as_root dnf install -y -q curl
    elif have pacman; then as_root pacman -Sy --noconfirm curl
    elif have zypper; then as_root zypper -n install curl
    elif have apk; then as_root apk add curl bash
    else die "curl is missing and I do not know this distro's package manager"; fi
  fi
fi

# ------------------------------------------------------------------ 3. Nix
load_nix() {
  local f
  for f in /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh "$HOME/.nix-profile/etc/profile.d/nix.sh"; do
    # shellcheck disable=SC1090
    if [ -r "$f" ]; then set +u; . "$f"; set -u; fi
  done
  PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"
  export PATH
}
load_nix
if ! have nix; then
  say "Installing Nix"
  if [ "$os" = linux ] && [ ! -d /run/systemd/system ]; then
    # No systemd (containers, WSL1, some minimal distros).
    curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s -- install linux --init none --no-confirm
  else
    curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s -- install --no-confirm
  fi
  load_nix
  have nix || die "Nix was installed but is not on PATH; open a new terminal and run this again"
fi
nix() { command nix --extra-experimental-features 'nix-command flakes' "$@"; }

# ------------------------------------------------------------- 4. the repo
self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$(dirname "$self")/flake.nix" ]; then
  DIR="$(cd "$(dirname "$self")" && pwd)" # running from a checkout: use it
else
  DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
  git() { if have git; then command git "$@"; else nix run nixpkgs#git -- "$@"; fi; }
  if [ -d "$DIR/.git" ]; then
    say "Updating $DIR"
    git -C "$DIR" pull --ff-only || warn "could not update $DIR; using it as it is"
  else
    say "Cloning $REPO into $DIR"
    if [ -n "$BRANCH" ]; then git clone --branch "$BRANCH" "$REPO" "$DIR"; else git clone "$REPO" "$DIR"; fi
  fi
fi
mkdir -p "$HOME/.config/dotfiles"
printf '%s\n' "$DIR" > "$HOME/.config/dotfiles/dir"

# Keep machine-only SSH hosts when ~/.ssh/config becomes managed.
if [ -f "$HOME/.ssh/config" ] && [ ! -L "$HOME/.ssh/config" ] && [ ! -e "$HOME/.ssh/config.local" ]; then
  cp -p "$HOME/.ssh/config" "$HOME/.ssh/config.local"
fi

# ------------------------------------------------------------- 5. apply it
if [ "$os" = darwin ]; then
  if [ "${DOTFILES_SKIP_BREW:-0}" != 1 ] && ! have brew && [ ! -x /opt/homebrew/bin/brew ] && [ ! -x /usr/local/bin/brew ]; then
    say "Installing Homebrew"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi

  say "Building the macOS configuration"
  out="$(nix build --impure --no-link --print-out-paths "$DIR#darwinConfigurations.$system.system")"

  # nix-darwin will not replace shell startup files it did not write.
  for f in /etc/bashrc /etc/zshrc /etc/zshenv; do
    if [ -f "$f" ] && [ ! -L "$f" ] && [ ! -e "$f.before-nix-darwin" ]; then
      sudo mv "$f" "$f.before-nix-darwin"
    fi
  done

  say "Applying it (asks for your password)"
  sudo env "PATH=$PATH" "DOTFILES_USER=$DOTFILES_USER" "DOTFILES_SKIP_BREW=${DOTFILES_SKIP_BREW:-0}" \
    "$out/sw/bin/darwin-rebuild" switch --impure --flake "$DIR#$system"
else
  desktop="${DOTFILES_DESKTOP:-}"
  if [ -z "$desktop" ]; then
    if [ -n "${XDG_CURRENT_DESKTOP:-}${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then desktop=1; else desktop=0; fi
  fi
  target="$system"
  [ "$desktop" = 1 ] && target="$system-desktop"

  # Graphics drivers first: the NVIDIA version decides what Nix installs.
  if [ "$desktop" = 1 ] && [ "${DOTFILES_SKIP_GPU:-0}" != 1 ]; then
    say "Graphics drivers"
    bash "$DIR/scripts/gpu-setup.sh" || warn "graphics driver setup did not finish; run it again with: dot gpu"
    if [ -r "$HOME/.config/dotfiles/nvidia.env" ]; then
      # shellcheck disable=SC1091
      . "$HOME/.config/dotfiles/nvidia.env"
    fi
  fi

  say "Applying the Linux configuration ($target)"
  nix run "$DIR#home-manager" -- switch -b pre-nix --impure --flake "$DIR#$target"

  # zsh as the login shell.
  zsh_path="$HOME/.nix-profile/bin/zsh"
  current_shell="$(getent passwd "$DOTFILES_USER" 2> /dev/null | cut -d: -f7 || true)"
  if [ -x "$zsh_path" ] && [ "$current_shell" != "$zsh_path" ]; then
    say "Making zsh the login shell"
    grep -qxF "$zsh_path" /etc/shells 2> /dev/null || echo "$zsh_path" | as_root tee -a /etc/shells > /dev/null || true
    as_root chsh -s "$zsh_path" "$DOTFILES_USER" || warn "could not change the login shell; run: chsh -s $zsh_path"
  fi

  # Docker Engine: a system service, so it cannot come from the user's Nix profile.
  if [ "${DOTFILES_SKIP_DOCKER:-0}" != 1 ] && ! have docker && [ -d /run/systemd/system ]; then
    say "Installing Docker Engine (docker, compose, buildx)"
    if curl -fsSL https://get.docker.com | as_root sh; then
      as_root usermod -aG docker "$DOTFILES_USER" || true
      echo "Log out and in again to use docker without sudo."
    else
      warn "Docker install failed; see https://docs.docker.com/engine/install/"
    fi
  fi

  # Graphical apps come from Nix. On a non-NixOS distro they need one root
  # step to find the GPU drivers; home-manager ships the script for it.
  if [ "$desktop" = 1 ] && [ ! -e /run/opengl-driver ]; then
    say "Connecting Nix apps to the GPU drivers"
    gpu_setup="$(nix build --impure --no-link --print-out-paths "$DIR#homeConfigurations.$target.config.targets.genericLinux.gpu.setupPackage" 2> /dev/null || true)"
    if [ -n "$gpu_setup" ] && [ -x "$gpu_setup/bin/non-nixos-gpu-setup" ]; then
      as_root "$gpu_setup/bin/non-nixos-gpu-setup" || warn "GPU setup failed; apps may fall back to software rendering"
    else
      warn "GPU setup script not found; apps may fall back to software rendering"
    fi
  fi
fi

# ----------------------------------------------------- 6. after the rebuild
# VS Code extensions (only the ones not installed yet).
code_bin=""
if have code; then code_bin="code"
elif [ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]; then
  code_bin="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
fi
if [ -n "$code_bin" ]; then
  say "Installing VS Code extensions"
  installed="$("$code_bin" --list-extensions 2> /dev/null | tr '[:upper:]' '[:lower:]' || true)"
  while read -r ext; do
    [ -n "$ext" ] || continue
    grep -qxF "$ext" <<< "$installed" || "$code_bin" --install-extension "$ext" < /dev/null > /dev/null 2>&1 || warn "could not install $ext"
  done < "$DIR/config/vscode/extensions.txt"
fi

PATH="$HOME/.nix-profile/bin:/etc/profiles/per-user/$DOTFILES_USER/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

if [ "${DOTFILES_SKIP_CLAUDE:-0}" != 1 ]; then
  say "Claude Code plugins and MCP servers"
  bash "$DIR/scripts/claude-setup.sh" || true
fi

if [ "${DOTFILES_SKIP_SSH:-0}" != 1 ] && interactive; then
  say "SSH key"
  bash "$DIR/scripts/ssh-setup.sh" || warn "SSH setup did not finish; run it again with: dot ssh"
fi

say "Done. Open a new terminal."
echo "What is left to do by hand is listed in $DIR/README.md"
