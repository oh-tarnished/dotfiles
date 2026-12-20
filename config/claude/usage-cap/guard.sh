#!/bin/bash
# PreToolUse hook: deny every tool call once plan usage reaches the cap, so the rest stays free.
#   caps: ~/.claude/usage-cap/cap-week (default 80) and cap-5h (default 90), each a number; 100 = no cap.
#   Switch off: touch ~/.claude/usage-cap/off
# Reads what statusline.sh recorded. A window whose reset time has passed no longer counts.
dir="$HOME/.claude/usage-cap"
[ -e "$dir/off" ] && exit 0
[ -s "$dir/usage.json" ] || exit 0
week=$(cat "$dir/cap-week" 2>/dev/null || echo 80)
five=$(cat "$dir/cap-5h" 2>/dev/null || echo 90)
jq -e --argjson week "$week" --argjson five "$five" '
  def over(w; cap): (w.used_percentage // 0) >= cap and ((w.resets_at // 0) == 0 or w.resets_at > now);
  over(.five_hour // {}; $five) or over(.seven_day // {}; $week)' "$dir/usage.json" >/dev/null 2>&1 || exit 0
msg=$(jq -r --argjson week "$week" --argjson five "$five" '"Usage cap reached: week \(.seven_day.used_percentage // "?")% (cap \($week)%), 5-hour \(.five_hour.used_percentage // "?")% (cap \($five)%). Stop working and tell the user; do not retry. To lift it: touch ~/.claude/usage-cap/off"' "$dir/usage.json")
jq -cn --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $m}}'
exit 0
