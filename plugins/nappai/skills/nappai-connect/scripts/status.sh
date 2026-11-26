#!/usr/bin/env bash
# Is this thing working? Answers what you need to know, without showing the credential.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAME="${NAPPAI_MCP_NAME:-nappai}"
CONFIG="${CODEX_HOME:-$HOME/.codex}/config.toml"

echo "== plugin =="
codex plugin list 2>/dev/null | grep -iE "^nappai@" | sed 's/^/  /' || echo "  the plugin doesn't show in codex plugin list"

echo
echo "== MCP server \"${NAME}\" in ${CONFIG} =="
# Se lee con tomllib y se tapa la cabecera: sin esto la credencial acabaría en la transcripción.
if ! python3 "${DIR}/codex_config.py" show "${CONFIG}" "${NAME}"; then
  echo "  not registered. Use the nappai-connect skill (scripts/connect.sh <url>)"
  exit 0
fi

echo
echo "== does it answer? =="
# La misma comprobación que hace Codex al arrancar: initialize + tools/list, con la credencial
# de la entrada (o de la variable que la entrada nombra).
python3 "${DIR}/mcp_check.py" codex "${CONFIG}" "${NAME}"

echo
echo "== credential =="
KEY_FILE="${NAPPAI_KEY_FILE:-$HOME/.nappai/api-key}"
mode_cfg="$(stat -c '%a' "${CONFIG}" 2>/dev/null || stat -f '%Lp' "${CONFIG}" 2>/dev/null)"
echo "  ${CONFIG} mode ${mode_cfg}$([ "${mode_cfg}" = "600" ] || echo ", should be 600 when it holds the key")"
if [ -r "${KEY_FILE}" ]; then
  mode="$(stat -c '%a' "${KEY_FILE}" 2>/dev/null || stat -f '%Lp' "${KEY_FILE}" 2>/dev/null)"
  echo "  ${KEY_FILE} present (mode ${mode}$([ "${mode}" = "600" ] || echo ", should be 600"))"
fi
