#!/usr/bin/env bash
# Checks a machine after bootstrap.sh. Used by CI; fine to run by hand too.
set -u
fail=0
ok() { printf '  ok    %s\n' "$1"; }
bad() { printf '  FAIL  %s\n' "$1"; fail=1; }
check() { # check "description" command...
  local what="$1"; shift
  if "$@" > /dev/null 2>&1; then ok "$what"; else bad "$what"; fi
}

user="$(id -un)"
PATH="$HOME/.nix-profile/bin:/etc/profiles/per-user/$user/bin:/run/current-system/sw/bin:/nix/var/nix/profiles/default/bin:$PATH"
export PATH

echo "Files"
check "zshrc is managed" test -L "$HOME/.zshrc"
check "SSH config exists" test -e "$HOME/.ssh/config"
check "git config exists" test -e "$HOME/.config/git/config"
check "starship config exists" test -e "$HOME/.config/starship.toml"
check "Claude settings copied" test -s "$HOME/.claude/settings.json"
check "Claude usage-cap hook is executable" test -x "$HOME/.claude/usage-cap/guard.sh"
check "dotfiles location recorded" test -s "$HOME/.config/dotfiles/dir"

echo "Tools"
for tool in git gh jq rg fd bat eza fzf delta dust duf procs btm sd xh jless tldr hyperfine tokei \
  zoxide starship atuin direnv lazygit tmux vim just dive kubectl helm go rustup node bun python3 uv buf; do
  check "$tool" zsh -ic "command -v $tool"
done

echo "Shell"
check "zsh starts without errors" zsh -ic 'exit 0'
check "oh-my-zsh loaded" zsh -ic '[[ -n $ZSH ]] && (( ${#plugins} > 5 ))'
check "plugin: git" zsh -ic 'alias gst'
check "plugin: jsontools" zsh -ic 'whence pp_json'
check "plugin: web-search" zsh -ic 'whence web_search'
check "autosuggestions loaded" zsh -ic 'whence _zsh_autosuggest_start'
check "syntax highlighting loaded" zsh -ic 'whence _zsh_highlight'
check "alias cd -> z" zsh -ic '[[ ${aliases[cd]} == z ]]'
check "alias ls -> eza" zsh -ic '[[ ${aliases[ls]} == eza* ]]'
check "function: dot" zsh -ic 'whence dot'
check "function: grelease" zsh -ic 'whence grelease'
check "function: devclean" zsh -ic 'whence devclean'
check "starship prompt" zsh -ic '[[ -n $STARSHIP_SHELL ]]'
check "fzf-tab loaded" zsh -ic 'whence fzf-tab-complete'
check "Ctrl-R is atuin" zsh -ic 'bindkey "^R" | grep -q atuin'
check "function: y (yazi)" zsh -ic 'whence y'
check "man pages use bat" zsh -ic '[[ $MANPAGER == *bat* ]]'

echo "Theme"
check "bat" sh -c 'grep -qi catppuccin "$HOME/.config/bat/config"'
check "btop" sh -c 'grep -qi catppuccin "$HOME/.config/btop/btop.conf"'
check "fzf" zsh -ic '[[ $FZF_DEFAULT_OPTS_FILE == *catppuccin* ]]'
check "delta" sh -c 'git config --get delta.features | grep -qi catppuccin'
check "lazygit" sh -c 'ls "$HOME/.config/lazygit/config.yml" "$HOME/Library/Application Support/lazygit/config.yml" 2>/dev/null | grep -q .'
check "EDITOR is vim" zsh -ic '[[ $EDITOR == vim ]]'

echo "Git"
check "user.name set" test -n "$(git config --get user.name)"
check "pull.rebase true" test "$(git config --get pull.rebase)" = true
check "push.autoSetupRemote true" test "$(git config --get push.autoSetupRemote)" = true
check "delta is the diff pager" sh -c 'git config --get pager.diff | grep -q delta'

if [ "$(uname -s)" = Darwin ]; then
  echo "macOS settings"
  check "Dock size 96" test "$(defaults read com.apple.dock tilesize)" = 96
  check "Dock magnification on" test "$(defaults read com.apple.dock magnification)" = 1
  check "Dock recents off" test "$(defaults read com.apple.dock show-recents)" = 0
  check "Dark mode" test "$(defaults read NSGlobalDomain AppleInterfaceStyle)" = Dark
  check "Key repeat 2" test "$(defaults read NSGlobalDomain KeyRepeat)" = 2
  check "Finder list view" test "$(defaults read com.apple.finder FXPreferredViewStyle)" = Nlsv
  check "Clock shows seconds" test "$(defaults read com.apple.menuextra.clock ShowSeconds)" = 1
  check "Spotlight Cmd+Space off" sh -c 'defaults export com.apple.symbolichotkeys - | plutil -extract AppleSymbolicHotKeys.64.enabled raw - | grep -q false'
  check "wallpaper file in place" test -e "$HOME/Pictures/Wallpapers/wallpaper.jpg"
  check "Ghostty config in place" test -e "$HOME/.config/ghostty/config"
  check "Ghostty theme set" grep -q '^theme = ' "$HOME/.config/ghostty/config"
  check "Touch ID for sudo" grep -q pam_tid /etc/pam.d/sudo_local
  check "darwin-rebuild installed" test -x /run/current-system/sw/bin/darwin-rebuild
fi

echo
if [ "$fail" = 0 ]; then echo "All checks passed."; else echo "Some checks failed."; fi
exit "$fail"
