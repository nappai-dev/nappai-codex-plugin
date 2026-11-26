#!/usr/bin/env bash
# Registers the NappAI MCP server in Codex (~/.codex/config.toml), checking the key first.
#
#   connect.sh <mcp-url>              the key goes into the server entry (http_headers)
#   connect.sh --env-var <mcp-url>    the entry reads it from NAPPAI_API_KEY at startup
#
# Es la comodidad, no el mecanismo: lo mismo se hace a mano pegando la tabla del README en el
# config.toml. Lo que añade es comprobar la credencial ANTES de guardarla.
set -uo pipefail
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ENV_VAR=""
if [ "${1:-}" = "--env-var" ]; then
  ENV_VAR="NAPPAI_API_KEY"
  shift
fi
URL="${1:-}"
if [ -z "${URL}" ]; then
  echo "[nappai] Missing the MCP URL. For example:" >&2
  echo "         connect.sh https://<host>/flow-editor-mcp/mcp" >&2
  exit 64
fi
case "${URL}" in
  */flow-editor-mcp/mcp) ;;
  *)
    # La otra superficie (`/assistant-mcp/mcp`) publica las mismas tools pero aísla el lienzo
    # del chat y descarta los efectos: se construiría bien y no se vería moverse nada.
    echo "[nappai] Warning: the URL doesn't end in /flow-editor-mcp/mcp, which is the external" >&2
    echo "[nappai] client surface. Carry on if that's deliberate." >&2
    ;;
esac

# shellcheck source=./credential.sh
source "${DIR}/credential.sh" || exit 78
if [ -n "${ENV_VAR}" ] && [ -z "${NAPPAI_API_KEY:-}" ]; then
  echo "[nappai] --env-var needs NAPPAI_API_KEY exported in this shell (and in every shell you" >&2
  echo "[nappai] open Codex from)." >&2
  exit 78
fi

NAME="${NAPPAI_MCP_NAME:-nappai}"
CONFIG="${CODEX_HOME:-$HOME/.codex}/config.toml"

# La credencial se comprueba ANTES de tocar la configuración. Guardar primero y descubrirlo
# luego deja un servidor que aparece en la lista y falla en cada arranque.
code="$(nappai_probe_initialize "${URL}")"
case "${code}" in
  200) echo "[nappai] the credential works against ${URL}" ;;
  401|403)
    echo "[nappai] The MCP rejected the credential (HTTP ${code}). It must be a PLATFORM API" >&2
    echo "[nappai] key — the one you call flows with — not a session token." >&2
    exit 77 ;;
  000)
    echo "[nappai] Couldn't reach ${URL}. If that's an internal address, you need the VPN." >&2
    exit 69 ;;
  *)
    echo "[nappai] Unexpected reply from the MCP (HTTP ${code}); leaving your config alone." >&2
    exit 69 ;;
esac

if ! command -v python3 >/dev/null 2>&1; then
  echo "[nappai] python3 is needed to edit ${CONFIG}. Add this table to it by hand:" >&2
  echo "" >&2
  echo "  [mcp_servers.${NAME}]" >&2
  echo "  url = \"${URL}\"" >&2
  echo "  http_headers = { Authorization = \"Bearer YOUR_API_KEY\" }" >&2
  echo "  startup_timeout_sec = 30" >&2
  echo "  tool_timeout_sec = 600" >&2
  exit 70
fi

# Volver a ejecutarlo REEMPLAZA la entrada: es lo que se hace al rotar la key o cambiar de
# despliegue, y es cuando más molestaría un duplicado.
extra=()
[ -n "${ENV_VAR}" ] && extra=(--env-var "${ENV_VAR}")
NAPPAI_KEY="${NAPPAI_KEY}" python3 "${DIR}/codex_config.py" set "${CONFIG}" "${NAME}" "${URL}" "${extra[@]}"
rc=$?
[ "${rc}" -eq 0 ] || exit "${rc}"

if [ -n "${ENV_VAR}" ]; then
  echo "[nappai] server \"${NAME}\" registered in ${CONFIG}; it reads the key from \$${ENV_VAR}."
else
  echo "[nappai] server \"${NAME}\" registered in ${CONFIG} (mode 600, tool timeout 600 s)."
fi
echo "[nappai] Start a new Codex session so it picks it up."
