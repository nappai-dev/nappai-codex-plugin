#!/usr/bin/env bash
# De dónde sale la API key. Se incluye (`source`) desde los demás scripts.
#
# NUNCA la imprime: la deja en `NAPPAI_KEY` y sólo informa por stderr de dónde la ha sacado.
# Orden: fichero 600 primero (el mismo que usa el plugin de Claude Code, así una persona con los
# dos plugins tiene la key en un solo sitio) y la variable NAPPAI_API_KEY después.
#
# POR QUÉ NO SE PASA COMO ARGUMENTO: lo que se teclea en la conversación entra en la
# transcripción y viaja al modelo en cada turno; un argumento además sale en `ps`. Un fichero
# 600 leído por un script no pasa por ninguna de las dos cosas.
KEY_FILE="${NAPPAI_KEY_FILE:-$HOME/.nappai/api-key}"
NAPPAI_KEY=""

if [ -r "${KEY_FILE}" ]; then
  # `tr -d` por el salto de línea que deja cualquier editor: una cabecera con `\n` da un 401
  # que no se parece en nada a «tu fichero tiene un retorno de carro de más».
  NAPPAI_KEY="$(tr -d '\r\n' < "${KEY_FILE}")"
  source_desc="${KEY_FILE}"
  mode="$(stat -c '%a' "${KEY_FILE}" 2>/dev/null || stat -f '%Lp' "${KEY_FILE}" 2>/dev/null)"
  if [ "${mode}" != "600" ]; then
    echo "[nappai] Warning: ${KEY_FILE} has mode ${mode}; it should be 600." >&2
    echo "[nappai]   chmod 600 ${KEY_FILE}" >&2
  fi
elif [ -n "${NAPPAI_API_KEY:-}" ]; then
  NAPPAI_KEY="${NAPPAI_API_KEY}"
  source_desc="the NAPPAI_API_KEY variable"
fi

if [ -z "${NAPPAI_KEY}" ]; then
  cat >&2 <<'TXT'
[nappai] I can't find your platform API key.

Leave it in a file only you can read (in your terminal, not in the chat):

    mkdir -p ~/.nappai
    printf '%s' 'YOUR_API_KEY' > ~/.nappai/api-key
    chmod 600 ~/.nappai/api-key

or export it as NAPPAI_API_KEY before starting Codex. Don't type the key into the chat:
what you type there stays in the conversation transcript and is sent to the model.
TXT
  return 1 2>/dev/null || exit 78
fi

echo "[nappai] credential taken from ${source_desc}" >&2

# Devuelve el código HTTP de un `initialize` MCP contra $1 con la key de NAPPAI_KEY. La key va
# por un fichero de cabeceras (`-H @fichero`) y no en la línea de órdenes, para que no salga en
# `ps` mientras curl corre.
nappai_probe_initialize() {
  local url="$1" hdr code
  hdr="$(mktemp)"
  chmod 600 "${hdr}"
  printf 'Authorization: Bearer %s\n' "${NAPPAI_KEY}" > "${hdr}"
  code="$(curl -s -o /dev/null -w '%{http_code}' -m 20 -X POST "${url}" \
    -H @"${hdr}" \
    -H 'Content-Type: application/json' \
    -H 'Accept: application/json, text/event-stream' \
    -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"nappai-codex-plugin","version":"1"}}}' 2>/dev/null)"
  rm -f "${hdr}"
  printf '%s' "${code}"
}
