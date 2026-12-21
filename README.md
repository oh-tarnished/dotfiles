# dotfiles

[![CI](https://github.com/oh-tarnished/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/oh-tarnished/dotfiles/actions/workflows/ci.yml)

One repo that rebuilds my machine on a freshly wiped Mac or any Linux machine:
tools, shell, apps, Dock, wallpaper and system settings. It uses
[Nix](https://nixos.org), so the whole setup is written down as code and one
command makes the machine match it.

## Install

```sh
bash <(curl -fsSL https://setup.oh-tarnished.dev)
```

No SSH key or GitHub login is needed. The script works out the operating system
and CPU by itself and shows each step as it runs.

```mermaid
flowchart LR
  A["1 Check the machine"] --> B["2 Prerequisites"]
  B --> C["3 Nix"]
  C --> D["4 Clone to ~/.dotfiles"]
  D --> E["5 Homebrew or graphics drivers"]
  E --> F["6 Build"]
  F --> G["7 Apply"]
  G --> H["8 Editors and Claude Code"]
  H --> I["9 SSH key"]
```

The nine steps of `bootstrap.sh`, in order. Step 5 installs Homebrew on a Mac
and graphics drivers on a Linux desktop.

| Machine | Supported | What applies the configuration |
| --- | --- | --- |
| Mac, Apple silicon | yes | nix-darwin and home-manager, then Homebrew for the apps |
| Linux, ARM64 or x86-64, any distro | yes | home-manager; Docker Engine by the script |
| Mac, Intel | no | nixpkgs dropped Intel Macs in release 26.11 |

It is safe to run again at any time.

| | |
| --- | --- |
| Files it would replace | kept with a `.pre-nix` ending |
| Log of the last run | `~/.cache/dotfiles/bootstrap.log` |
| A Mac app that fails to install | reported as a warning; everything else is still applied |
| Plain output, no colours or spinners | `DOTFILES_PLAIN=1` |
| Skip a part | `DOTFILES_SKIP_BREW`, `_DOCKER`, `_GPU`, `_CLAUDE`, `_SSH` set to `1` |

## Daily use

| Command | What it does |
| --- | --- |
| `dot` or `dot apply` | make this machine match the repo |
| `dot update` | update every package to the newest version, then apply |
| `dot ssh` | create an SSH key and add it to GitHub |
| `dot dev` | install the go / cargo / npm / uv command-line tools |
| `dot claude` | install Claude Code plugins and MCP servers (run again after `dot ssh` for plugins from private repos) |
| `dot gpu` | Linux: install graphics drivers (NVIDIA, AMD, Intel) |
| `dot work` | install Homebrew packages from private taps (macOS, needs SSH) |
| `dot cd` | go to the checkout |

## What the terminal gives you

| Key or command | What it does |
| --- | --- |
| Tab | completion as a fuzzy picker with previews (fzf-tab) |
| Ctrl-R | searchable history with folder, time and exit code (atuin) |
| Ctrl-T, Alt-C | pick a file / jump to a folder (fzf with fd and bat) |
| `cd` | learns your folders: `cd dot` jumps to the best match (zoxide) |
| `ls`, `ll`, `cat` | eza with icons and git status; bat with syntax colours |
| `y` | file manager; you stay in the folder you end in (yazi) |
| `lg` | git in a full-screen view, diffs through delta; `|` for side-by-side (lazygit) |
| `git diff`, `git log -p` | syntax-coloured diffs with line numbers (delta) |
| `man` | coloured man pages (bat) |
| `tldr <command>` | short examples instead of a man page |
| `sudo` on a Mac | approve with Touch ID |

One theme, Catppuccin Mocha, is used by all of them and by Ghostty and the
install script. Change `flavor` in `home/theme.nix` (and the `theme` line in
`config/ghostty/config`) to switch.

Commits are signed with your SSH key once `dot ssh` has run, so GitHub shows
them as Verified.

## How it fits together

```mermaid
flowchart TD
  I["identity.nix"] --> F["flake.nix"]
  F -- macOS --> D["darwin/"]
  F -- Linux --> H["home/"]
  D --> H
  D -.-> B["darwin/Brewfile"]
  C["config/"] -.-> H
  C -.-> D
```

`flake.nix` picks the configuration for this operating system and CPU; macOS
adds `darwin/` on top of the `home/` that both systems share.

| Path | Job |
| --- | --- |
| `bootstrap.sh` | the one script: installs Nix, clones, builds, applies |
| `flake.nix` | entry point; picks the configuration for this OS and CPU |
| `identity.nix` | git name and email, time zone |
| `home/` | everything in the home folder, shared by macOS and Linux |
| `darwin/` | macOS only: system settings, Dock, Touch ID for sudo, the Brewfile |
| `config/` | plain config files the Nix modules read |
| `scripts/` | SSH key, graphics drivers, Claude and dev-tool setup |
| `assets/` | wallpaper, keyboard layout, Raycast export |
| `.github/` | CI workflow and the post-install checks |

The login name is read from the machine when the configuration is built (that
is why commands pass `--impure`), so nothing is tied to one user name or host.

## Where things are

| I want to change… | Edit |
| --- | --- |
| command-line tools (macOS and Linux), Linux desktop apps | `home/packages.nix` |
| Mac apps (casks) and Mac-only tools (formulae) | `darwin/Brewfile` |
| packages from private taps | `darwin/Brewfile.work` |
| go / cargo / npm / uv tools | `scripts/dev-tools.sh` |
| macOS settings and the Dock | `darwin/defaults.nix` |
| macOS keyboard shortcuts | `config/macos/symbolichotkeys.json` |
| wallpaper | `assets/wallpaper.jpg` |
| Linux (GNOME) dock and desktop settings | `home/desktop.nix` |
| zsh: aliases, plugins, history | `home/shell.nix` |
| colour theme of every terminal tool | `home/theme.nix` |
| Ghostty | `config/ghostty/config` |
| Linux graphics drivers | `scripts/gpu-setup.sh` |
| zsh functions | `config/zsh/functions.zsh` |
| prompt | `config/starship.toml` |
| git name and email, time zone, login-window text | `identity.nix` |
| SSH client settings | `home/ssh.nix` |
| VS Code settings and extensions | `config/vscode/` |
| Zed settings | `config/zed/settings.json` |
| Claude Code settings, plugins, MCP servers | `config/claude/` |

Settings files for VS Code, Zed and Claude Code are copied once, when the file
does not exist yet, because those apps rewrite their own settings. To push a
change from the repo to a machine, delete the file there and run `dot apply`.

## Linux graphics drivers

On a Linux desktop the script sets up the graphics card before anything else
(`scripts/gpu-setup.sh`, or `dot gpu`):

| Card | What happens |
| --- | --- |
| AMD, Intel | The driver is part of the Linux kernel. Mesa, Vulkan and firmware are installed from the distro. Apps installed by Nix bring their own, newer Mesa. |
| NVIDIA | The proprietary driver is installed from the distro's own source (Ubuntu: `ubuntu-drivers`, Fedora: RPM Fusion, Arch: `nvidia-open`, Debian: `nvidia-driver`). **Reboot, then run `dot apply` once more.** With Secure Boot on, accept the key enrolment (MOK) screen during that reboot. |

Apps installed by Nix must use the exact NVIDIA version the system runs. The
script reads that version and passes it to the flake, so after a driver update
run `dot apply` again.

## Checks (CI)

Every push runs `.github/workflows/ci.yml`.

```mermaid
flowchart LR
  P["push"] --> L["Lint"]
  P --> E["Evaluate"]
  L --> B["Build"]
  E --> B
  L --> N["Install"]
  E --> N
  L --> G["gpu-setup.sh"]
  B --> O["CI passed"]
  N --> O
  G --> O
```

Lint and Evaluate run first; Build, Install and the graphics script start only
when both pass.

| Job | What it proves |
| --- | --- |
| Lint · shell, Nix, config | scripts pass ShellCheck; Nix is formatted and has no dead code; JSON/TOML parse; no secrets |
| Evaluate | every configuration (macOS, Linux x86-64/ARM64, desktop, NVIDIA) is valid |
| Build | every package exists and downloads, on real x86-64, ARM64 and macOS runners |
| Install | `bootstrap.sh` runs on a clean Linux and macOS machine, the result is checked (`.github/scripts/verify.sh`), and a second run is harmless |

Not covered by CI: the Mac apps from Homebrew, graphics drivers on real
hardware, and the Linux desktop (wallpaper, dock), since runners have neither a
GPU nor a desktop.

## What is not in this repo

Secrets are never stored here. On a new machine these are still done by hand:

- **Sign in**: Apple ID / iCloud, `claude` (`/login`), `gh` (done by `dot ssh`),
  Docker, and each app.
- **App Store apps**: Xcode, Pages, Numbers, Keynote.
- **Raycast**: settings live in an encrypted database. Export on the old machine
  (Raycast → Settings → Advanced → Export), import on the new one. An old export
  from 2023 is in `assets/`. Extensions in use: Music, YouTube Music. Hotkey:
  Cmd+Space (the Spotlight shortcut is already switched off by this repo).
- **Login items**: Wispr Flow, Raycast, NordVPN add themselves when first opened.
- **FileVault**: turn on in System Settings → Privacy & Security.
- **Keyboard**: `assets/moonlander_config.bin` is the ZSA Moonlander layout; flash
  it with Keymapp (`brew install --cask keymapp`).
- **Claude MCP servers tied to a local project** (`freebusy`, `virya-amr`): add
  them again after cloning those projects. Only `bacnet` and `norn` are restored.
- **Claude agents and skills** in `~/.claude/agents` and `~/.claude/skills`: they
  hold company material, so they are not in this public repo.
- **Text replacements** (System Settings → Keyboard): synced by iCloud.
