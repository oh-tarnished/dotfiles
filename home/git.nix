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
      push.autoSetupRemote = true;
      pull.rebase = true;
    };
  };
}
