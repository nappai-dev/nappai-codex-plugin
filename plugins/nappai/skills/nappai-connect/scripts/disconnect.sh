#!/usr/bin/env bash
# Takes the NappAI MCP server out of Codex. The key file (~/.nappai/api-key) is left alone:
# the Claude Code plugin may be using it too.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAME="${NAPPAI_MCP_NAME:-nappai}"
CONFIG="${CODEX_HOME:-$HOME/.codex}/config.toml"

if python3 "${DIR}/codex_config.py" remove "${CONFIG}" "${NAME}"; then
  echo "[nappai] server \"${NAME}\" taken out of ${CONFIG}. Start a new Codex session."
else
  echo "[nappai] server \"${NAME}\" wasn't registered in ${CONFIG}."
fi
