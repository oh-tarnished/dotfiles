# ~/.ssh/config. The key itself is never in this repo: scripts/ssh-setup.sh
# creates a new one on each machine and adds it to GitHub.
_:
{
  home.file.".ssh/config".text = ''
    # Hosts that belong to one machine only go in this file (not in the repo).
    Include ~/.ssh/config.local

    Host github.com
      HostName github.com
      User git
      IdentityFile ~/.ssh/id_ed25519
      AddKeysToAgent yes
      IgnoreUnknown UseKeychain
      UseKeychain yes
  '';
}
