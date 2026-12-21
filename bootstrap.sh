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
#   DOTFILES_SKIP_GPU=1      Linux: do not install graphics drivers
#   DOTFILES_SKIP_BREW=1     macOS: do not install Homebrew or the Mac apps
#   DOTFILES_SKIP_CLAUDE=1   do not install Claude Code plugins and MCP servers
#   DOTFILES_SKIP_SSH=1      do not offer to create an SSH key
#   DOTFILES_PLAIN=1         plain output: no colours, spinners or build viewer
set -euo pipefail

REPO="${DOTFILES_REPO:-https://github.com/oh-tarnished/dotfiles.git}"
BRANCH="${DOTFILES_BRANCH:-}"
TOTAL_STEPS=9

# ============================================================ progress display
# Colours, spinners and the live build view are used only in a real terminal.
# In a pipe or in CI the same steps print as plain lines.
FANCY=0
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${DOTFILES_PLAIN:-0}" != 1 ] && [ "${TERM:-dumb}" != dumb ]; then
  FANCY=1
fi
UTF=0
case "${LC_ALL:-${LC_CTYPE:-${LANG:-}}}" in *UTF-8* | *utf8* | *UTF8*) UTF=1 ;; esac

if [ "$FANCY" = 1 ]; then
  # Catppuccin Mocha, the same palette the tools use (home/theme.nix).
  C_MAUVE=$'\033[38;2;203;166;247m' C_BLUE=$'\033[38;2;137;180;250m'
  C_GREEN=$'\033[38;2;166;227;161m' C_YELLOW=$'\033[38;2;249;226;175m'
  C_RED=$'\033[38;2;243;139;168m' C_DIM=$'\033[38;2;108;112;134m'
  C_BOLD=$'\033[1m' C_OFF=$'\033[0m'
else
  C_MAUVE='' C_BLUE='' C_GREEN='' C_YELLOW='' C_RED='' C_DIM='' C_BOLD='' C_OFF=''
fi
if [ "$UTF" = 1 ]; then
  S_OK='✓' S_FAIL='✗' S_WARN='⚠' S_SKIP='·' S_INFO='›' S_BAR='│' S_RULE='━━'
  FRAMES=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
else
  S_OK='ok' S_FAIL='xx' S_WARN='!!' S_SKIP='--' S_INFO='>' S_BAR='|' S_RULE='=='
  # shellcheck disable=SC1003
  FRAMES=('|' '/' '-' '\')
fi

mkdir -p "$HOME/.cache/dotfiles"
LOG="$HOME/.cache/dotfiles/bootstrap.log"
: > "$LOG"

T0=$SECONDS
STEP=0
STEP_TITLE=""
STEP_START=$SECONDS
STEP_WARNED=0
WARNINGS=0
SUMMARY=()
FINISHED=0

have() { command -v "$1" > /dev/null 2>&1; }
interactive() { [ -r /dev/tty ] && [ -w /dev/tty ] && (: < /dev/tty) 2> /dev/null; }
fmt_time() { # fmt_time seconds -> "1m 05s" or "8s"
  if [ "$1" -ge 60 ]; then printf '%dm %02ds' $(($1 / 60)) $(($1 % 60)); else printf '%ds' "$1"; fi
}

ok() { printf '  %s%s%s %s\n' "$C_GREEN" "$S_OK" "$C_OFF" "$*"; }
info() { printf '  %s%s%s %s\n' "$C_BLUE" "$S_INFO" "$C_OFF" "$*"; }
skip() { printf '  %s%s %s%s\n' "$C_DIM" "$S_SKIP" "$*" "$C_OFF"; }
warn() {
  WARNINGS=$((WARNINGS + 1))
  STEP_WARNED=1
  printf '  %s%s %s%s\n' "$C_YELLOW" "$S_WARN" "$*" "$C_OFF" >&2
}
die() {
  printf '  %s%s %s%s\n' "$C_RED" "$S_FAIL" "$*" "$C_OFF" >&2
  exit 1
}

close_step() {
  [ "$STEP" -gt 0 ] || return 0
  local mark="$S_OK"
  [ "$STEP_WARNED" = 1 ] && mark="$S_WARN"
  SUMMARY+=("$mark|$STEP_TITLE|$((SECONDS - STEP_START))")
}
step() { # step "Title": start the next numbered section
  close_step
  STEP=$((STEP + 1))
  STEP_TITLE="$1"
  STEP_START=$SECONDS
  STEP_WARNED=0
  printf '\n%s%s%s %s%s[%d/%d]%s %s%s%s\n' "$C_MAUVE" "$S_RULE" "$C_OFF" "$C_BOLD" "$C_MAUVE" "$STEP" "$TOTAL_STEPS" "$C_OFF" "$C_BOLD" "$1" "$C_OFF"
  printf '\n===== [%d/%d] %s\n' "$STEP" "$TOTAL_STEPS" "$1" >> "$LOG"
}

# spin "label" command...: run quietly behind a spinner that shows the elapsed
# time and the newest line of output. On failure the last lines are printed.
spin() {
  local label="$1"
  shift
  local start=$SECONDS rc=0
  printf '\n$ %s\n' "$*" >> "$LOG"
  if [ "$FANCY" != 1 ]; then
    printf '  %s %s...\n' "$S_INFO" "$label"
    set +e
    "$@" < /dev/null 2>&1 | tee -a "$LOG"
    rc=${PIPESTATUS[0]}
    set -e
  else
    "$@" < /dev/null >> "$LOG" 2>&1 &
    local pid=$! i=0 cols last
    cols="$(tput cols 2> /dev/null || echo 80)"
    printf '\033[?25l'
    while kill -0 "$pid" 2> /dev/null; do
      last="$(tail -n 1 "$LOG" 2> /dev/null | LC_ALL=C tr -d '\000-\037' | LC_ALL=C sed 's/\[[0-9;]*[A-Za-z]//g' | cut -c1-$((cols > 60 ? cols - ${#label} - 22 : 20)))"
      printf '\r\033[K  %s%s%s %s %s%s  %s%s' "$C_MAUVE" "${FRAMES[i % ${#FRAMES[@]}]}" "$C_OFF" "$label" "$C_DIM" "$(fmt_time $((SECONDS - start)))" "$last" "$C_OFF"
      i=$((i + 1))
      sleep 0.1
    done
    set +e
    wait "$pid"
    rc=$?
    set -e
    printf '\r\033[K\033[?25h'
  fi
  if [ "$rc" = 0 ]; then
    printf '  %s%s%s %s %s%s%s\n' "$C_GREEN" "$S_OK" "$C_OFF" "$label" "$C_DIM" "$(fmt_time $((SECONDS - start)))" "$C_OFF"
  else
    printf '  %s%s %s%s\n' "$C_RED" "$S_FAIL" "$label" "$C_OFF"
    if [ "$FANCY" = 1 ]; then
      tail -n 25 "$LOG" | while IFS= read -r line; do printf '    %s%s %s%s\n' "$C_DIM" "$S_BAR" "$line" "$C_OFF"; done
    fi
  fi
  return "$rc"
}

# stream "label" command...: run with its output shown live, indented.
stream() {
  local label="$1"
  shift
  local start=$SECONDS rc=0 line
  printf '\n$ %s\n' "$*" >> "$LOG"
  printf '  %s%s%s %s\n' "$C_BLUE" "$S_INFO" "$C_OFF" "$label"
  set +e
  "$@" 2>&1 | tee -a "$LOG" | while IFS= read -r line; do
    printf '    %s%s%s %s\n' "$C_DIM" "$S_BAR" "$C_OFF" "$line"
  done
  rc=${PIPESTATUS[0]}
  set -e
  if [ "$rc" = 0 ]; then
    printf '  %s%s%s %s %s%s%s\n' "$C_GREEN" "$S_OK" "$C_OFF" "$label" "$C_DIM" "$(fmt_time $((SECONDS - start)))" "$C_OFF"
  else
    printf '  %s%s %s%s\n' "$C_RED" "$S_FAIL" "$label" "$C_OFF"
  fi
  return "$rc"
}

on_exit() {
  local rc=$?
  [ "$FANCY" = 1 ] && printf '\033[?25h'
  [ -n "${KEEPALIVE_PID:-}" ] && kill "$KEEPALIVE_PID" 2> /dev/null
  if [ "$rc" != 0 ] && [ "$FINISHED" != 1 ]; then
    printf '\n%s%s Stopped in step %d: %s%s\n' "$C_RED" "$S_FAIL" "$STEP" "$STEP_TITLE" "$C_OFF" >&2
    printf '%sFull log: %s%s\n' "$C_DIM" "$LOG" "$C_OFF" >&2
    printf '%sIt is safe to fix the problem and run this script again.%s\n' "$C_DIM" "$C_OFF" >&2
  fi
  exit "$rc"
}
trap on_exit EXIT

# Casks in the Brewfile whose app is already in /Applications but was not
# installed by Homebrew. Homebrew would try to take such an app over, and macOS
# refuses that for an app that is open or protected, so they are left alone.
unmanaged_casks() { # unmanaged_casks brew Brewfile -> names, space separated
  local brew_bin="$1" brewfile="$2" jq_bin="" listed installed c token app missing=() out=""
  for c in jq "/etc/profiles/per-user/$DOTFILES_USER/bin/jq" /run/current-system/sw/bin/jq "$HOME/.nix-profile/bin/jq"; do
    if command -v "$c" > /dev/null 2>&1; then
      jq_bin="$c"
      break
    fi
  done
  [ -n "$jq_bin" ] || return 0
  listed="$(sed -n 's/^cask "\([^"]*\)".*/\1/p' "$brewfile")"
  installed="$("$brew_bin" list --cask -1 2> /dev/null || true)"
  for c in $listed; do
    grep -qxF "${c##*/}" <<< "$installed" || missing+=("$c")
  done
  [ "${#missing[@]}" -gt 0 ] || return 0
  # shellcheck disable=SC2016
  while IFS="$(printf '\t')" read -r token app; do
    [ -e "/Applications/${app##*/}" ] || continue
    for c in "${missing[@]}"; do
      [ "${c##*/}" = "$token" ] && out="$out $c"
    done
  done < <(HOMEBREW_NO_AUTO_UPDATE=1 "$brew_bin" info --json=v2 --cask "${missing[@]}" 2> /dev/null \
    | "$jq_bin" -r '.casks[] | .token as $t | .artifacts[]? | .app? // empty | .[] | select(type == "string") | "\($t)\t\(.)"' 2> /dev/null)
  printf '%s' "${out# }"
}

# Run as root: directly when we are root, otherwise through sudo.
as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; elif have sudo; then sudo "$@"; else return 1; fi
}

printf '\n%s%s◆ dotfiles%s  %srebuild this machine from the repo%s\n' "$C_BOLD" "$C_MAUVE" "$C_OFF" "$C_DIM" "$C_OFF"

# ================================================================== 1. machine
step "Checking this machine"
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

desktop=1
if [ "$os" = linux ]; then
  desktop="${DOTFILES_DESKTOP:-}"
  if [ -z "$desktop" ]; then
    if [ -n "${XDG_CURRENT_DESKTOP:-}${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then desktop=1; else desktop=0; fi
  fi
fi
target="$system"
[ "$os" = linux ] && [ "$desktop" = 1 ] && target="$system-desktop"

if [ "$os" = darwin ]; then
  ok "macOS $(sw_vers -productVersion 2> /dev/null || echo '?'), Apple silicon"
else
  # shellcheck disable=SC1091
  ok "$(. /etc/os-release 2> /dev/null && echo "${PRETTY_NAME:-Linux}" || echo Linux), $arch, $([ "$desktop" = 1 ] && echo desktop || echo 'no desktop')"
fi
ok "user $DOTFILES_USER, configuration $target"

# Ask for the password once, up front, and keep it fresh while we work.
KEEPALIVE_PID=""
if [ "$(id -u)" -ne 0 ] && have sudo && ! sudo -n true 2> /dev/null; then
  if interactive; then
    info "Some steps need administrator rights. Enter your password once:"
    # shellcheck disable=SC2024
    sudo -v < /dev/tty
    (while kill -0 "$$" 2> /dev/null; do
      sudo -n true 2> /dev/null
      sleep 50
    done) &
    KEEPALIVE_PID=$!
  fi
fi

# ============================================================ 2. prerequisites
step "System prerequisites"
if [ "$os" = darwin ]; then
  if xcode-select -p > /dev/null 2>&1; then
    skip "Apple Command Line Tools: already installed"
  else
    install_clt() {
      local marker=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress clt
      touch "$marker"
      clt="$(softwareupdate -l 2> /dev/null | sed -n 's/^.*Label: \(Command Line Tools.*\)$/\1/p' | sort -V | tail -1)"
      [ -n "$clt" ] && softwareupdate -i "$clt" --verbose
      rm -f "$marker"
      xcode-select -p > /dev/null 2>&1
    }
    if ! spin "Apple Command Line Tools" install_clt; then
      xcode-select --install > /dev/null 2>&1 || true
      info "Finish the install in the window that opened; waiting for it..."
      until xcode-select -p > /dev/null 2>&1; do sleep 5; done
      ok "Apple Command Line Tools"
    fi
  fi
else
  if have curl; then
    skip "curl: already installed"
  else
    install_curl() {
      if have apt-get; then as_root apt-get update -qq && as_root apt-get install -y -qq curl ca-certificates
      elif have dnf; then as_root dnf install -y -q curl
      elif have pacman; then as_root pacman -Sy --noconfirm curl
      elif have zypper; then as_root zypper -n install curl
      elif have apk; then as_root apk add curl bash
      else return 1; fi
    }
    spin "curl" install_curl || die "curl is missing and I do not know this distro's package manager"
  fi
fi

# ======================================================================= 3. Nix
step "Nix"
load_nix() {
  local f
  for f in /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh "$HOME/.nix-profile/etc/profile.d/nix.sh"; do
    # shellcheck disable=SC1090
    if [ -r "$f" ]; then
      set +u
      . "$f"
      set -u
    fi
  done
  PATH="/nix/var/nix/profiles/default/bin:$HOME/.nix-profile/bin:$PATH"
  export PATH
}
load_nix
if have nix; then
  skip "already installed ($(command nix --version 2> /dev/null | head -1))"
else
  install_nix() {
    if [ "$os" = linux ] && [ ! -d /run/systemd/system ]; then
      # No systemd (containers, WSL1, some minimal distros).
      curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s -- install linux --init none --no-confirm
    else
      curl --proto '=https' --tlsv1.2 -fsSL https://install.determinate.systems/nix | sh -s -- install --no-confirm
    fi
  }
  spin "Installing Nix" install_nix || die "Nix did not install"
  load_nix
  have nix || die "Nix was installed but is not on PATH; open a new terminal and run this again"
fi
nix() { command nix --extra-experimental-features 'nix-command flakes' "$@"; }

# ================================================================ 4. the repo
step "Dotfiles repository"
self="${BASH_SOURCE[0]:-}"
if [ -n "$self" ] && [ -f "$(dirname "$self")/flake.nix" ]; then
  DIR="$(cd "$(dirname "$self")" && pwd)" # running from a checkout: use it
  skip "using this checkout: $DIR"
else
  DIR="${DOTFILES_DIR:-$HOME/.dotfiles}"
  git() { if have git; then command git "$@"; else nix run nixpkgs#git -- "$@"; fi; }
  if [ -d "$DIR/.git" ]; then
    spin "Updating $DIR" git -C "$DIR" pull --ff-only || warn "could not update $DIR; using it as it is"
  elif [ -n "$BRANCH" ]; then
    spin "Cloning into $DIR (branch $BRANCH)" git clone --branch "$BRANCH" "$REPO" "$DIR" || die "could not clone $REPO"
  else
    spin "Cloning into $DIR" git clone "$REPO" "$DIR" || die "could not clone $REPO"
  fi
fi
mkdir -p "$HOME/.config/dotfiles"
printf '%s\n' "$DIR" > "$HOME/.config/dotfiles/dir"

# Keep machine-only SSH hosts when ~/.ssh/config becomes managed.
if [ -f "$HOME/.ssh/config" ] && [ ! -L "$HOME/.ssh/config" ] && [ ! -e "$HOME/.ssh/config.local" ]; then
  cp -p "$HOME/.ssh/config" "$HOME/.ssh/config.local"
  ok "kept your SSH hosts in ~/.ssh/config.local"
fi

# ======================================= 5. package managers and drivers
if [ "$os" = darwin ]; then
  step "Homebrew"
  if [ "${DOTFILES_SKIP_BREW:-0}" = 1 ]; then
    skip "skipped (DOTFILES_SKIP_BREW=1)"
  elif have brew || [ -x /opt/homebrew/bin/brew ] || [ -x /usr/local/bin/brew ]; then
    skip "already installed"
  else
    install_brew() {
      NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    }
    spin "Installing Homebrew" install_brew || die "Homebrew did not install"
  fi
else
  step "Graphics drivers"
  if [ "$desktop" != 1 ]; then
    skip "no desktop on this machine"
  elif [ "${DOTFILES_SKIP_GPU:-0}" = 1 ]; then
    skip "skipped (DOTFILES_SKIP_GPU=1)"
  else
    # First, because the NVIDIA driver version decides what Nix installs.
    stream "Detecting and installing drivers" bash "$DIR/scripts/gpu-setup.sh" \
      || warn "graphics driver setup did not finish; run it again with: dot gpu"
    if [ -r "$HOME/.config/dotfiles/nvidia.env" ]; then
      # shellcheck disable=SC1091
      . "$HOME/.config/dotfiles/nvidia.env"
    fi
  fi
fi

# ==================================================================== 6. build
step "Building the configuration"
if [ "$os" = darwin ]; then
  attr="$DIR#darwinConfigurations.$system.system"
else
  attr="$DIR#homeConfigurations.$target.activationPackage"
fi

# In a terminal, nix-output-monitor draws a live tree of what is being
# downloaded and built. Everywhere else, Nix prints its normal lines.
NOM=""
if [ "$FANCY" = 1 ]; then
  fetch_nom() { nix build --no-link --inputs-from "$DIR" nixpkgs#nix-output-monitor; }
  if spin "Preparing the build viewer" fetch_nom; then
    NOM="$(nix build --no-link --print-out-paths --inputs-from "$DIR" nixpkgs#nix-output-monitor 2> /dev/null)/bin/nom"
    [ -x "$NOM" ] || NOM=""
  fi
fi
build_start=$SECONDS
if [ -n "$NOM" ]; then
  info "Downloading and building packages"
  set +e
  nix build --impure --no-link "$attr" --log-format internal-json -v 2>&1 | "$NOM" --json
  rc=${PIPESTATUS[0]}
  set -e
  [ "$rc" = 0 ] || die "the build failed"
  ok "Packages ready $C_DIM$(fmt_time $((SECONDS - build_start)))$C_OFF"
else
  stream "Downloading and building packages" nix build --impure --no-link "$attr" || die "the build failed"
fi
out="$(nix build --impure --no-link --print-out-paths "$attr" 2>> "$LOG")"

# ==================================================================== 7. apply
step "Applying the configuration"
if [ "$os" = darwin ]; then
  # nix-darwin will not replace shell startup files it did not write.
  for f in /etc/bashrc /etc/zshrc /etc/zshenv; do
    if [ -f "$f" ] && [ ! -L "$f" ] && [ ! -e "$f.before-nix-darwin" ]; then
      sudo mv "$f" "$f.before-nix-darwin"
    fi
  done
  stream "System settings, Dock, apps and home folder" \
    sudo env "PATH=$PATH" "DOTFILES_USER=$DOTFILES_USER" \
    "$out/sw/bin/darwin-rebuild" switch --impure --flake "$DIR#$system" \
    || die "applying the configuration failed"

  # Mac apps. Run after the settings are in place, and a failure here is a
  # warning: one app that will not install must not stop everything else.
  brew_bin="$(command -v brew || true)"
  [ -n "$brew_bin" ] || for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [ -x "$b" ] && brew_bin="$b" && break
  done
  if [ "${DOTFILES_SKIP_BREW:-0}" = 1 ]; then
    skip "Mac apps: skipped (DOTFILES_SKIP_BREW=1)"
  elif [ -z "$brew_bin" ]; then
    warn "Mac apps: Homebrew not found"
  else
    cask_skip="$(unmanaged_casks "$brew_bin" "$DIR/darwin/Brewfile")"
    [ -z "$cask_skip" ] || info "already installed outside Homebrew, left alone: $cask_skip"
    run_bundle() {
      # Homebrew prints one line per file when macOS refuses a change; drop those.
      HOMEBREW_BUNDLE_CASK_SKIP="$cask_skip" "$brew_bin" bundle --no-upgrade --file "$DIR/darwin/Brewfile" 2>&1 \
        | grep --line-buffered -v ': Operation not permitted$'
      return "${PIPESTATUS[0]}"
    }
  fi
  if [ "${DOTFILES_SKIP_BREW:-0}" != 1 ] && [ -n "$brew_bin" ] && ! stream "Mac apps from darwin/Brewfile" run_bundle; then
    failed="$(grep -E '^Installing .* has failed!$' "$LOG" | sed -e 's/^Installing //' -e 's/ has failed!$//' | sort -u | tr '\n' ' ')"
    warn "these apps did not install: ${failed:-see the log}"
    info "An app that is already in /Applications and is open, or that macOS protects,"
    info "cannot be taken over. Quit it, allow your terminal under System Settings >"
    info "Privacy & Security > App Management, then run: dot apply"
  fi
else
  # Files that are in the way are kept with a .pre-nix ending.
  stream "Home folder: shell, tools and settings" env HOME_MANAGER_BACKUP_EXT=pre-nix "$out/activate" \
    || die "applying the configuration failed"

  # zsh as the login shell.
  zsh_path="$HOME/.nix-profile/bin/zsh"
  current_shell="$(getent passwd "$DOTFILES_USER" 2> /dev/null | cut -d: -f7 || true)"
  if [ ! -x "$zsh_path" ] || [ "$current_shell" = "$zsh_path" ]; then
    skip "login shell: already zsh"
  else
    set_shell() {
      grep -qxF "$zsh_path" /etc/shells 2> /dev/null || echo "$zsh_path" | as_root tee -a /etc/shells > /dev/null
      as_root chsh -s "$zsh_path" "$DOTFILES_USER"
    }
    spin "Making zsh the login shell" set_shell || warn "could not change the login shell; run: chsh -s $zsh_path"
  fi

  # Docker Engine: a system service, so it cannot come from the user's Nix profile.
  if [ "${DOTFILES_SKIP_DOCKER:-0}" = 1 ]; then
    skip "Docker Engine: skipped (DOTFILES_SKIP_DOCKER=1)"
  elif have docker; then
    skip "Docker Engine: already installed"
  elif [ ! -d /run/systemd/system ]; then
    skip "Docker Engine: needs systemd, not available here"
  else
    install_docker() {
      curl -fsSL https://get.docker.com | as_root sh && as_root usermod -aG docker "$DOTFILES_USER"
    }
    if spin "Installing Docker Engine (docker, compose, buildx)" install_docker; then
      info "Log out and in again to use docker without sudo."
    else
      warn "Docker install failed; see https://docs.docker.com/engine/install/"
    fi
  fi

  # Graphical apps come from Nix. On a non-NixOS distro they need one root
  # step to find the GPU drivers; home-manager ships the script for it.
  if [ "$desktop" = 1 ] && [ ! -e /run/opengl-driver ]; then
    link_gpu() {
      local setup
      setup="$(nix build --impure --no-link --print-out-paths "$DIR#homeConfigurations.$target.config.targets.genericLinux.gpu.setupPackage")"
      as_root "$setup/bin/non-nixos-gpu-setup"
    }
    spin "Connecting Nix apps to the GPU drivers" link_gpu || warn "GPU link failed; apps may fall back to software rendering"
  fi
fi

PATH="$HOME/.nix-profile/bin:/etc/profiles/per-user/$DOTFILES_USER/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

# ======================================================== 8. editors and Claude
step "Editors and Claude Code"
code_bin=""
if have code; then
  code_bin="code"
elif [ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]; then
  code_bin="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
fi
if [ -z "$code_bin" ]; then
  skip "VS Code extensions: VS Code is not installed here"
else
  install_extensions() {
    local installed ext failed=0
    installed="$("$code_bin" --list-extensions 2> /dev/null | tr '[:upper:]' '[:lower:]' || true)"
    while read -r ext; do
      [ -n "$ext" ] || continue
      grep -qxF "$ext" <<< "$installed" && continue
      echo "installing $ext"
      "$code_bin" --install-extension "$ext" > /dev/null 2>&1 || { echo "FAILED $ext"; failed=1; }
    done < "$DIR/config/vscode/extensions.txt"
    return "$failed"
  }
  spin "VS Code extensions" install_extensions || warn "some VS Code extensions did not install (see $LOG)"
fi

if [ "${DOTFILES_SKIP_CLAUDE:-0}" = 1 ]; then
  skip "Claude Code plugins: skipped (DOTFILES_SKIP_CLAUDE=1)"
else
  spin "Claude Code plugins and MCP servers" bash "$DIR/scripts/claude-setup.sh" || warn "Claude setup did not finish; run it again with: dot claude"
fi

# ================================================================== 9. SSH key
step "SSH key"
if [ "${DOTFILES_SKIP_SSH:-0}" = 1 ]; then
  skip "skipped (DOTFILES_SKIP_SSH=1)"
elif ! interactive; then
  skip "no terminal to ask questions in; run later with: dot ssh"
else
  bash "$DIR/scripts/ssh-setup.sh" || warn "SSH setup did not finish; run it again with: dot ssh"
fi

# ====================================================================== summary
close_step
FINISHED=1
printf '\n%s%s%s %s%sDone in %s%s\n\n' "$C_MAUVE" "$S_RULE" "$C_OFF" "$C_BOLD" "$C_GREEN" "$(fmt_time $((SECONDS - T0)))" "$C_OFF"
for row in "${SUMMARY[@]}"; do
  mark="${row%%|*}"
  rest="${row#*|}"
  colour="$C_GREEN"
  [ "$mark" = "$S_WARN" ] && colour="$C_YELLOW"
  printf '  %s%s%s %-34s %s%s%s\n' "$colour" "$mark" "$C_OFF" "${rest%|*}" "$C_DIM" "$(fmt_time "${rest##*|}")" "$C_OFF"
done
printf '\n'
if [ "$WARNINGS" -gt 0 ]; then
  printf '  %s%s %d warning(s) above. Full log: %s%s\n' "$C_YELLOW" "$S_WARN" "$WARNINGS" "$LOG" "$C_OFF"
fi
printf '  %s%s%s Open a new terminal to start using it.\n' "$C_BLUE" "$S_INFO" "$C_OFF"
printf '  %s%s%s What is left to do by hand: %s/README.md\n\n' "$C_BLUE" "$S_INFO" "$C_OFF" "$DIR"
