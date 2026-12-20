#!/usr/bin/env bash
# Linux graphics drivers, from scratch. Finds the graphics cards, installs the
# distro's newest driver for each, and records the NVIDIA driver version so the
# Nix-installed apps can be matched to it. Run with: dot gpu
#
#   AMD / Intel  the driver is part of the Linux kernel; this installs Mesa,
#                Vulkan and firmware. Nix apps bring their own (newer) Mesa.
#   NVIDIA       installs the proprietary driver from the distro's own source:
#                Ubuntu: ubuntu-drivers   Fedora: RPM Fusion   Arch: nvidia-open
#                A reboot is needed before the driver is in use.
set -euo pipefail

have() { command -v "$1" > /dev/null 2>&1; }
warn() { printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2; }
as_root() {
  if [ "$(id -u)" -eq 0 ]; then "$@"; elif have sudo; then sudo "$@"; else return 1; fi
}

[ "$(uname -s)" = Linux ] || { echo "gpu-setup: Linux only."; exit 0; }

state="$HOME/.config/dotfiles"
mkdir -p "$state"

# ---- which cards are there? (PCI class 0x03 = display, vendor ID = maker)
nvidia=0 amd=0 intel=0
for dev in /sys/bus/pci/devices/*; do
  [ -r "$dev/class" ] || continue
  case "$(cat "$dev/class")" in 0x03*) ;; *) continue ;; esac
  case "$(cat "$dev/vendor")" in
    0x10de) nvidia=1 ;;
    0x1002) amd=1 ;;
    0x8086) intel=1 ;;
  esac
done
echo "Graphics cards: nvidia=$nvidia amd=$amd intel=$intel"

# ---- which distro?
id="" like=""
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  id="$(. /etc/os-release && echo "${ID:-}")"
  # shellcheck disable=SC1091
  like="$(. /etc/os-release && echo "${ID_LIKE:-}")"
fi
family=other
case " $id $like " in
  *" ubuntu "*) family=ubuntu ;;
  *" debian "*) family=debian ;;
  *" fedora "*) family=fedora ;;
  *" arch "*) family=arch ;;
esac

# ---- AMD / Intel: Mesa, Vulkan, firmware
if [ "$amd" = 1 ] || [ "$intel" = 1 ]; then
  echo "Installing Mesa, Vulkan and firmware"
  case "$family" in
    ubuntu) as_root apt-get install -y -qq libgl1-mesa-dri mesa-vulkan-drivers linux-firmware ;;
    debian) as_root apt-get install -y -qq libgl1-mesa-dri mesa-vulkan-drivers ;;
    fedora) as_root dnf install -y -q mesa-dri-drivers mesa-vulkan-drivers linux-firmware ;;
    arch)
      pkgs="mesa linux-firmware"
      [ "$amd" = 1 ] && pkgs="$pkgs vulkan-radeon"
      [ "$intel" = 1 ] && pkgs="$pkgs vulkan-intel"
      # shellcheck disable=SC2086
      as_root pacman -S --needed --noconfirm $pkgs
      ;;
    *) warn "unknown distro '$id': install Mesa and Vulkan drivers with its package manager" ;;
  esac || warn "could not install the Mesa packages"
fi

# ---- NVIDIA: proprietary driver
nvidia_version() {
  if [ -r /sys/module/nvidia/version ]; then
    cat /sys/module/nvidia/version
  elif have modinfo; then
    modinfo -F version nvidia 2> /dev/null || true
  fi
}

rm -f "$state/nvidia.env"
if [ "$nvidia" = 1 ]; then
  version="$(nvidia_version)"
  if [ -z "$version" ]; then
    echo "Installing the NVIDIA driver"
    case "$family" in
      ubuntu)
        as_root apt-get install -y -qq ubuntu-drivers-common
        as_root ubuntu-drivers install
        ;;
      debian)
        as_root apt-get install -y -qq nvidia-driver firmware-misc-nonfree \
          || warn "enable the 'contrib non-free non-free-firmware' components first: https://wiki.debian.org/NvidiaGraphicsDrivers"
        ;;
      fedora)
        rel="$(rpm -E %fedora)"
        as_root dnf install -y \
          "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$rel.noarch.rpm" \
          "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$rel.noarch.rpm"
        as_root dnf install -y akmod-nvidia xorg-x11-drv-nvidia-cuda
        ;;
      arch) as_root pacman -S --needed --noconfirm nvidia-open nvidia-utils ;;
      *) warn "unknown distro '$id': install the NVIDIA driver with its package manager" ;;
    esac || warn "the NVIDIA driver did not install"
    version="$(nvidia_version)"
    echo
    echo "Reboot to start using the NVIDIA driver, then run 'dot apply' once more."
    echo "With Secure Boot on, the reboot asks you to enrol a key (MOK): accept it."
  fi

  if [ -n "$version" ]; then
    case "$(uname -m)" in aarch64 | arm64) arch=aarch64 ;; *) arch=x86_64 ;; esac
    cache="$state/nvidia-$version-$arch.hash"
    if [ ! -s "$cache" ]; then
      url="https://download.nvidia.com/XFree86/Linux-$arch/$version/NVIDIA-Linux-$arch-$version.run"
      echo "Fetching NVIDIA $version libraries for Nix apps"
      nix --extra-experimental-features 'nix-command flakes' store prefetch-file --json "$url" \
        | sed -n 's/.*"hash":"\([^"]*\)".*/\1/p' > "$cache" || true
    fi
    if [ -s "$cache" ]; then
      {
        echo "export DOTFILES_NVIDIA_VERSION='$version'"
        echo "export DOTFILES_NVIDIA_SHA256='$(cat "$cache")'"
      } > "$state/nvidia.env"
      echo "NVIDIA driver $version recorded."
    else
      rm -f "$cache"
      warn "could not fetch NVIDIA $version from download.nvidia.com; Nix apps will use software rendering"
    fi
  fi
fi

# ---- let this user reach the GPU
for group in video render; do
  if getent group "$group" > /dev/null 2>&1; then
    as_root usermod -aG "$group" "$(id -un)" 2> /dev/null || true
  fi
done
