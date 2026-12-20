#!/bin/bash
# Status line: shows plan usage and records it for the usage-cap hook (guard.sh).
# Claude Code sends JSON on stdin; rate_limits is present on subscription plans after the first reply.
in=$(cat)
dir="$HOME/.claude/usage-cap"
five=$(printf '%s' "$in" | jq -r '.rate_limits.five_hour.used_percentage // empty' 2>/dev/null)
week=$(printf '%s' "$in" | jq -r '.rate_limits.seven_day.used_percentage // empty' 2>/dev/null)
if [ -n "$five$week" ]; then
  printf '%s' "$in" | jq -c '{five_hour: .rate_limits.five_hour, seven_day: .rate_limits.seven_day, at: now | floor}' > "$dir/usage.json.tmp" 2>/dev/null && mv "$dir/usage.json.tmp" "$dir/usage.json"
fi
capw=$(cat "$dir/cap-week" 2>/dev/null || echo 80); cap5=$(cat "$dir/cap-5h" 2>/dev/null || echo 90)
model=$(printf '%s' "$in" | jq -r '.model.display_name // empty' 2>/dev/null)
off=""; [ -e "$dir/off" ] && off=" (cap off)"
printf '%s  week %s%% of %s%%  5h %s%% of %s%%%s' "${model:-Claude}" "${week:-?}" "$capw" "${five:-?}" "$cap5" "$off"
