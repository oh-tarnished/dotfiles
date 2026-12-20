# Settings for apps that rewrite their own settings file (VS Code, Zed,
# Claude Code). These are copied once, only when the file does not exist yet,
# so the app can keep editing them. To push a change from the repo to a
# machine, delete the file there and run "dot apply".
{
  pkgs,
  lib,
  desktop,
  ...
}:
let
  mac = pkgs.stdenv.hostPlatform.isDarwin;
  vscodeUser = if mac then "Library/Application Support/Code/User" else ".config/Code/User";
  zedDir = if mac then "Library/Application Support/Zed" else ".config/zed";
in
{
  home.activation.seedAppSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    ''
      seed() {
        if [ ! -e "$2" ]; then
          run mkdir -p "$(dirname "$2")"
          run install -m 0644 "$1" "$2"
        fi
      }
      seed ${../config/claude/settings.json} "$HOME/.claude/settings.json"
      for f in guard.sh statusline.sh cap-5h cap-week; do
        seed ${../config/claude/usage-cap}/$f "$HOME/.claude/usage-cap/$f"
      done
      [ -e "$HOME/.claude/usage-cap/guard.sh" ] && run chmod +x "$HOME/.claude/usage-cap/guard.sh" "$HOME/.claude/usage-cap/statusline.sh"
    ''
    + lib.optionalString desktop ''
      seed ${../config/vscode/settings.json} "$HOME/${vscodeUser}/settings.json"
      seed ${../config/zed/settings.json} "$HOME/${zedDir}/settings.json"
    ''
  );
}
