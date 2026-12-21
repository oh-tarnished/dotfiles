# dotfiles

[![CI](https://github.com/oh-tarnished/dotfiles/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/oh-tarnished/dotfiles/actions/workflows/ci.yml)

One repo that rebuilds my machine — tools, shell, apps, Dock, wallpaper and
system settings — on a freshly wiped Mac or any Linux machine.

It uses [Nix](https://nixos.org): the whole setup is written down as code, and
one command makes the machine match it.

## Install on a new machine

```sh
bash <(curl -fsSL https://setup.oh-tarnished.dev)
```

That address is a redirect to `bootstrap.sh` in this repo (see "Short install
address" below). The long form always works too:

```sh
bash <(curl -fsSL https://raw.githubusercontent.com/oh-tarnished/dotfiles/main/bootstrap.sh)
```

No SSH key or GitHub login is needed: the repo is public and is cloned over
HTTPS. The script works out the operating system and CPU by itself and shows
each step as it goes: a spinner with a timer for quiet steps, a live tree of
what is being downloaded and built, and a summary at the end.

```mermaid
flowchart TD
    start(["bash &lt;(curl -fsSL https://setup.oh-tarnished.dev)"]) --> detect["1 · Check the machine<br/>OS, CPU, desktop or not"]
    detect --> prereq["2 · Prerequisites<br/>Command Line Tools or curl"]
    prereq --> nix["3 · Install Nix"]
    nix --> repo["4 · Clone this repo to ~/.dotfiles"]
    repo --> which{"macOS or Linux?"}
    which -- macOS --> brew["5 · Install Homebrew"]
    which -- Linux --> gpu["5 · Graphics drivers<br/>NVIDIA, AMD, Intel"]
    brew --> build["6 · Build the configuration<br/>download every package"]
    gpu --> build
    build --> apply{"7 · Apply"}
    apply -- macOS --> darwin["nix-darwin: settings, Dock, home folder<br/>then Homebrew: Mac apps"]
    apply -- Linux --> hm["home-manager<br/>home folder, zsh, Docker Engine"]
    darwin --> extras["8 · VS Code extensions<br/>Claude Code plugins"]
    hm --> extras
    extras --> ssh["9 · SSH key<br/>create it, add it to GitHub, sign commits"]
    ssh --> done(["Done: open a new terminal"])
```

It is safe to run again at any time. Files it would replace are kept with a
`.pre-nix` ending. The full log of the last run is in
`~/.cache/dotfiles/bootstrap.log`. Set `DOTFILES_PLAIN=1` for plain output.

| Machine | Supported | What applies the configuration |
| --- | --- | --- |
| Mac, Apple silicon | yes | nix-darwin + home-manager + Homebrew |
| Linux, ARM64 or x86-64, any distro | yes | home-manager; Docker Engine by the script |
| Mac, Intel | no | nixpkgs dropped Intel Macs in release 26.11 |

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
just run `dot apply` again.

## Checks (CI)

Every push runs `.github/workflows/ci.yml`:

```mermaid
flowchart LR
    push(["push or pull request"]) --> lint["Lint<br/>shell · Nix · config"]
    push --> eval["Evaluate<br/>6 configurations"]
    lint --> build["Build<br/>Linux x86-64 · Linux ARM64 · macOS"]
    eval --> build
    lint --> install["Install<br/>run bootstrap.sh, check, run again"]
    eval --> install
    lint --> gpu["GPU script<br/>no-GPU machine"]
    build --> ok(["CI passed"])
    install --> ok
    gpu --> ok
```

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

## Short install address

Goal: `bash <(curl -fsSL https://setup.oh-tarnished.dev)`

`oh-tarnished.dev` is on Cloudflare, so this is one DNS record and one redirect
rule (dashboard → the domain):

1. **DNS → Records → Add record**: type `AAAA`, name `setup`, content `100::`,
   proxy **on** (orange cloud). The address is a placeholder; the redirect
   answers before it is ever used.
2. **Rules → Redirect Rules → Create rule**: when *Hostname equals*
   `setup.oh-tarnished.dev`, then *Static* redirect to
   `https://raw.githubusercontent.com/oh-tarnished/dotfiles/main/bootstrap.sh`,
   status `302`, "preserve query string" off.

`curl -L` follows the redirect, and Cloudflare provides the HTTPS certificate
(`.dev` domains only work over HTTPS). Because it is a redirect, the address
always serves the newest `bootstrap.sh` on `main`; nothing to redeploy.

Reference: <https://developers.cloudflare.com/rules/url-forwarding/single-redirects/>

## How it fits together

```mermaid
flowchart TD
    flake["flake.nix<br/>picks the configuration for this OS and CPU"]
    id["identity.nix<br/>git name, email, time zone"] --> flake
    flake --> mac["macOS<br/>darwinConfigurations.aarch64-darwin"]
    flake --> linux["Linux<br/>homeConfigurations.&lt;cpu&gt;-linux[-desktop]"]

    mac --> darwin["darwin/<br/>system settings · Dock · Touch ID sudo"]
    mac --> brewfile["darwin/Brewfile<br/>Mac apps"]
    mac --> home
    linux --> home

    home["home/<br/>shared by both systems"]
    home --> pkgs["packages.nix<br/>command-line tools · Linux desktop apps"]
    home --> shell["shell.nix<br/>zsh · plugins · aliases · fzf · atuin"]
    home --> theme["theme.nix<br/>one colour theme everywhere"]
    home --> git["git.nix · ssh.nix"]
    home --> desktop["desktop.nix<br/>wallpaper · Ghostty · GNOME dock"]
    home --> apps["apps.nix<br/>VS Code · Zed · Claude settings"]

    config["config/<br/>plain config files"] -.read by.-> home
    config -.read by.-> darwin
```

```
bootstrap.sh         the one script: installs Nix, clones, applies
flake.nix            entry point; picks the configuration for this OS and CPU
identity.nix         git name/email, time zone
home/                everything in the home folder, shared by macOS and Linux
darwin/              macOS only: system settings, Dock, Homebrew
config/              plain config files the Nix modules read
scripts/             SSH key, graphics drivers, Claude and dev-tool setup
assets/              wallpaper, keyboard layout, Raycast export
.github/             CI workflow and the post-install checks
```

The login name is read from the machine when the configuration is built (that
is why commands pass `--impure`), so nothing is tied to one user name or host.
