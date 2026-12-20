{ identity, ... }:
{
  # delta: readable, syntax-highlighted git diffs.
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      line-numbers = true;
    };
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
    ignores = [
      ".DS_Store"
      "**/.claude/settings.local.json"
    ];
    settings = {
      user = {
        name = identity.gitName;
        email = identity.gitEmail;
      };
      # Commit signing is switched on by scripts/ssh-setup.sh, which writes
      # this file once the machine has an SSH key. Until then it is ignored.
      include.path = "~/.config/git/signing.inc";
      push.autoSetupRemote = true;
      pull.rebase = true;
    };
  };
}
