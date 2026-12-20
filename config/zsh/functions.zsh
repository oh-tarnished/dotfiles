# Shell functions. Sourced from ~/.zshrc (see home/shell.nix).

# dot: manage this dotfiles checkout.
dot() {
  local dir
  dir="$(cat "$HOME/.config/dotfiles/dir" 2>/dev/null)"
  [[ -d $dir ]] || dir="$HOME/.dotfiles"
  case "${1:-apply}" in
    apply)  "$dir/bootstrap.sh" ;;
    update) (cd "$dir" && nix flake update) && "$dir/bootstrap.sh" ;;
    ssh)    "$dir/scripts/ssh-setup.sh" ;;
    dev)    "$dir/scripts/dev-tools.sh" ;;
    claude) "$dir/scripts/claude-setup.sh" ;;
    gpu)    "$dir/scripts/gpu-setup.sh" ;;
    work)   brew bundle --file "$dir/darwin/Brewfile.work" ;;
    cd)     builtin cd "$dir" ;;
    edit)   "${EDITOR:-vi}" "$dir" ;;
    *)
      print "Usage: dot [apply|update|ssh|dev|claude|gpu|work|cd|edit]"
      print "  apply   rebuild this machine from the flake (default)"
      print "  update  update flake inputs, then apply"
      print "  ssh     create an SSH key and add it to GitHub"
      print "  dev     install go/cargo/npm/uv command-line tools"
      print "  claude  install Claude Code plugins and MCP servers"
      print "  gpu     install Linux graphics drivers (NVIDIA, AMD, Intel)"
      print "  work    install Homebrew packages from private taps (macOS)"
      return 1 ;;
  esac
}

# grelease <tag> [--force]: create and push a tag.
grelease() {
    local tag force
    tag="${1:-}"
    force="${2:-}"

    if [[ -z "$tag" ]]; then
        echo "Usage: grelease <tag> [--force]"
        return 1
    fi

    if [[ "$force" == "--force" ]]; then
        git tag -d "$tag" 2>/dev/null || true
        git push origin ":refs/tags/$tag"
    fi

    git tag "$tag"
    git push origin "$tag"
}

logtree() {
    git log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) - %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(bold yellow)%d%C(reset)' --all
}

myip() {
    if [[ "$(uname)" == "Darwin" ]]; then
        ifconfig | grep 'inet ' | grep -v 127.0.0.1 | awk '{print $2}'
    else
        hostname -I | awk '{print $1}'
    fi
}

killport() {
    lsof -ti tcp:"$1" | xargs -r kill -9
}

# HTTP/3 probes. The curl from Nix has HTTP/3 built in.
h3()  { curl --http3-only -k -s -D /dev/stderr "$@"; echo; }
h3v() { curl --http3-only -k -s -v -o /dev/null "$@"; }
h3t() { curl --http3-only -k -s -o /dev/null -w 'proto:   HTTP/%{http_version}\nremote:  %{remote_ip}:%{remote_port}\nstatus:  %{response_code}\nsize:    %{size_download} B\ndns:     %{time_namelookup}s\nconnect: %{time_connect}s\ntls:     %{time_appconnect}s\nttfb:    %{time_starttransfer}s\ntotal:   %{time_total}s\n' "$@"; }
