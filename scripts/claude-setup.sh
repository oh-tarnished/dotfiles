#!/usr/bin/env bash
# Restores the Claude Code setup: plugin marketplaces, plugins and MCP servers.
# Settings (model, theme, hooks, status line) are copied by "dot apply".
# Signing in is manual: run "claude" and use /login.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
settings="$here/config/claude/settings.json"
mcp="$here/config/claude/mcp.json"

command -v claude > /dev/null 2>&1 || { echo "claude is not installed yet; skipping."; exit 0; }
command -v jq > /dev/null 2>&1 || { echo "jq is not installed yet; skipping."; exit 0; }

echo "==> Plugin marketplaces"
{
  echo "anthropics/claude-plugins-official"
  echo "neondatabase/agent-skills"
  jq -r '.extraKnownMarketplaces[].source.repo' "$settings"
} | sort -u | while read -r repo; do
  claude plugin marketplace add "$repo" < /dev/null || true
done

echo "==> Plugins"
jq -r '.enabledPlugins | to_entries[] | select(.value) | .key' "$settings" | while read -r plugin; do
  claude plugin install "$plugin" --scope user < /dev/null || true
done

echo "==> MCP servers"
jq -r '.mcpServers | keys[]' "$mcp" | while read -r name; do
  if claude mcp get "$name" < /dev/null > /dev/null 2>&1; then
    echo "$name: already added"
  else
    claude mcp add-json --scope user "$name" "$(jq -c --arg n "$name" '.mcpServers[$n]' "$mcp")" < /dev/null || true
  fi
done
