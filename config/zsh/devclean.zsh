# devclean — free disk space used by Rust build output and JS dependencies.
# Sourced from ~/.zshrc. Run "devclean -h" for usage.

devclean() {
  emulate -L zsh
  setopt extended_glob null_glob

  local dry=0 yes=0 caches=0
  local -a roots
  while (( $# )); do
    case "$1" in
      -n|--dry-run) dry=1 ;;
      -y|--yes)     yes=1 ;;
      -c|--caches)  caches=1 ;;
      -h|--help)
        cat <<'EOF'
Usage: devclean [-n] [-y] [-c] [dir ...]

Deletes, under each dir (default: ~/Projects):
  target/        Rust build output (only where a Cargo.toml sits next to it)
  node_modules/  JS dependencies (npm, pnpm, bun, yarn)

Options:
  -n, --dry-run  list what would be deleted and the total size, delete nothing
  -y, --yes      do not ask for confirmation
  -c, --caches   also clear global caches: cargo registry/git, npm, pnpm store, bun
  -h, --help     show this help

Everything removed is rebuilt by cargo build / npm|pnpm|bun install.
EOF
        return 0 ;;
      -*) print -u2 "devclean: unknown option $1"; return 2 ;;
      *)  roots+=("$1") ;;
    esac
    shift
  done
  (( ${#roots} )) || roots=("$HOME/Projects")

  local -a found
  local root d
  for root in $roots; do
    [[ -d $root ]] || { print -u2 "devclean: no such directory: $root"; continue; }
    # Prune at each match so we never descend into node_modules or target.
    while IFS= read -r -d '' d; do
      if [[ ${d:t} == target ]]; then
        [[ -f ${d:h}/Cargo.toml ]] && found+=("$d")
      else
        found+=("$d")
      fi
    done < <(find "$root" \( -name .git -o -name node_modules -o -name target \) -type d -prune \
               ! -name .git -print0 2>/dev/null)
  done

  local total_kb=0 kb
  if (( ${#found} )); then
    print "Found ${#found} folder(s):"
    for d in $found; do
      kb=$(du -sk "$d" 2>/dev/null | cut -f1)
      (( total_kb += kb ))
      printf '  %8s  %s\n' "$(( kb / 1024 ))M" "$d"
    done
    printf 'Project folders total: %.1f GB\n' "$(( total_kb / 1048576.0 ))"
  else
    print "No target/ or node_modules/ folders found."
  fi

  local -a cache_dirs
  if (( caches )); then
    cache_dirs=(
      "$HOME/.cargo/registry/cache" "$HOME/.cargo/registry/src"
      "$HOME/.cargo/git/checkouts" "$HOME/.cargo/git/db"
      "$HOME/.npm/_cacache" "$HOME/.bun/install/cache"
    )
    print "Global caches:"
    for d in $cache_dirs; do
      [[ -d $d ]] && printf '  %8s  %s\n' "$(du -sh "$d" 2>/dev/null | cut -f1)" "$d"
    done
    command -v pnpm >/dev/null && print "  (plus: pnpm store prune)"
  fi

  (( dry )) && { print "Dry run: nothing deleted."; return 0; }
  (( ${#found} || caches )) || return 0

  if (( ! yes )); then
    local reply
    read -q "reply?Delete all of the above? [y/N] " || { print "\nCancelled."; return 1; }
    print
  fi

  for d in $found; do
    rm -rf -- "$d" && print "removed $d"
  done

  if (( caches )); then
    for d in $cache_dirs; do
      [[ -d $d ]] && rm -rf -- "$d" && print "removed $d"
    done
    command -v pnpm >/dev/null && pnpm store prune
  fi

  print "Done. Disk now:"
  df -h "$HOME" | tail -1
}
