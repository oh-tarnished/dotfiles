#!/usr/bin/env bash
# Creates an SSH key for this machine and adds it to your GitHub account.
# Safe to run again: it never overwrites an existing key. Run with: dot ssh
set -euo pipefail

key="$HOME/.ssh/id_ed25519"
host="$(uname -n | cut -d. -f1)"
label="$(id -un)@$host"

ask() { # ask "question" -> 0 for yes
  local reply
  printf '%s [y/N] ' "$1" > /dev/tty
  read -r reply < /dev/tty || return 1
  case "$reply" in y | Y | yes | YES) return 0 ;; *) return 1 ;; esac
}

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

if [ -f "$key" ]; then
  echo "SSH key already exists: $key"
else
  echo "Creating a new SSH key ($label). Choose a passphrase when asked."
  ssh-keygen -t ed25519 -a 100 -C "$label" -f "$key" < /dev/tty
fi

# Remember the passphrase: Keychain on macOS, the running agent on Linux.
if [ "$(uname -s)" = "Darwin" ]; then
  /usr/bin/ssh-add --apple-use-keychain "$key" < /dev/tty || true
elif [ -n "${SSH_AUTH_SOCK:-}" ]; then
  ssh-add "$key" < /dev/tty || true
fi

echo
echo "Public key:"
cat "$key.pub"
echo

if ! command -v gh > /dev/null 2>&1; then
  echo "GitHub CLI (gh) not found. Add the key above at https://github.com/settings/ssh/new"
  exit 0
fi

if ask "Sign in to GitHub and add this key to your account?"; then
  if ! gh auth status -h github.com > /dev/null 2>&1; then
    gh auth login -h github.com -p ssh --skip-ssh-key -s admin:public_key,admin:ssh_signing_key -w < /dev/tty
  fi
  gh config set git_protocol ssh -h github.com
  gh alias set co 'pr checkout' --clobber > /dev/null 2>&1 || true
  if ! gh ssh-key add "$key.pub" -t "$label" 2> /tmp/gh-ssh-key.err; then
    if grep -qi 'already' /tmp/gh-ssh-key.err; then
      echo "Key is already on GitHub."
    elif grep -qi 'admin:public_key' /tmp/gh-ssh-key.err; then
      gh auth refresh -h github.com -s admin:public_key < /dev/tty
      gh ssh-key add "$key.pub" -t "$label"
    else
      cat /tmp/gh-ssh-key.err >&2
    fi
  fi
  rm -f /tmp/gh-ssh-key.err

  # Sign commits with the same key, so GitHub shows them as "Verified".
  if gh ssh-key add "$key.pub" --type signing -t "$label (signing)" 2> /tmp/gh-ssh-key.err \
    || grep -qi 'already' /tmp/gh-ssh-key.err; then
    email="$(git config --get user.email || true)"
    mkdir -p "$HOME/.config/git"
    printf '%s %s\n' "$email" "$(cut -d' ' -f1,2 "$key.pub")" > "$HOME/.config/git/allowed_signers"
    cat > "$HOME/.config/git/signing.inc" << EOF
[gpg]
	format = ssh
[gpg "ssh"]
	allowedSignersFile = $HOME/.config/git/allowed_signers
[user]
	signingkey = $key.pub
[commit]
	gpgsign = true
[tag]
	gpgsign = true
EOF
    echo "Commit signing is on."
  else
    echo "Could not add the signing key (run: gh auth refresh -h github.com -s admin:ssh_signing_key, then dot ssh):"
    cat /tmp/gh-ssh-key.err >&2
  fi
  rm -f /tmp/gh-ssh-key.err

  echo "Testing the connection to GitHub..."
  ssh -o StrictHostKeyChecking=accept-new -T git@github.com || true

  # From now on, push and pull this dotfiles checkout over SSH.
  dir="$(cat "$HOME/.config/dotfiles/dir" 2> /dev/null || true)"
  if [ -n "$dir" ] && [ -d "$dir/.git" ]; then
    url="$(git -C "$dir" remote get-url origin 2> /dev/null || true)"
    case "$url" in
      https://github.com/*)
        git -C "$dir" remote set-url origin "git@github.com:${url#https://github.com/}"
        echo "Dotfiles remote now uses SSH."
        ;;
    esac
  fi
fi
