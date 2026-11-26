#!/usr/bin/env python3
"""Edita la entrada del MCP de NappAI en el ``config.toml`` de Codex.

    codex_config.py set    <config.toml> <name> <url> [--env-var NAME]
    codex_config.py remove <config.toml> <name>
    codex_config.py show   <config.toml> <name>

POR QUÉ NO ``codex mcp add``: no tiene opción para una cabecera fija ni para el timeout de las
tools. Sólo sabe ``--bearer-token-env-var``, que obliga a exportar la key en cada terminal desde
la que se abra Codex; quien lo prefiera así lo tiene con ``--env-var``. Lo normal es dejarla en
``http_headers``, que es lo que hace el plugin de Claude Code con ``~/.claude.json``.

La key NO llega por argumento (saldría en ``ps``): se lee de la variable ``NAPPAI_KEY`` que deja
``credential.sh``.

El TOML se edita como TEXTO y no se reescribe entero: un ``tomllib`` + volcado perdería los
comentarios y el orden del fichero de la persona. Se quita la tabla ``[mcp_servers.<name>]`` (y
sus subtablas ``[mcp_servers.<name>.*]``), se añade la nueva al final y, si hay ``tomllib``
(Python 3.11+), se comprueba que el resultado se sigue leyendo antes de guardarlo.
"""

from __future__ import annotations

import os
import re
import sys
import tempfile

# 10 min: el tope de una ejecución en el servidor. Aplicar un flujo grande o ejecutarlo tarda
# más que el minuto por defecto, y sin esto la llamada falla aunque el servidor la termine bien.
TOOL_TIMEOUT_SEC = 600
STARTUP_TIMEOUT_SEC = 30

_HEADER = re.compile(r"^\s*\[\s*([^\[\]]+?)\s*\]\s*(#.*)?$")


def _parts(dotted: str) -> list[str]:
    """``mcp_servers."nappai".x`` → ``['mcp_servers', 'nappai', 'x']`` (sin comillas)."""
    out, cur, quote = [], "", None
    for ch in dotted:
        if quote:
            if ch == quote:
                quote = None
            else:
                cur += ch
        elif ch in "\"'":
            quote = ch
        elif ch == ".":
            out.append(cur.strip())
            cur = ""
        else:
            cur += ch
    out.append(cur.strip())
    return out


def _is_ours(header: str, name: str) -> bool:
    parts = _parts(header)
    return len(parts) >= 2 and parts[0] == "mcp_servers" and parts[1] == name


def strip_server(text: str, name: str) -> str:
    """Quita la tabla del servidor y sus subtablas; deja todo lo demás tal cual."""
    lines = text.splitlines(keepends=True)
    out: list[str] = []
    skipping = False
    for line in lines:
        if line.lstrip().startswith("[["):
            skipping = False  # un array de tablas nunca es nuestro, y cierra la tabla anterior
        else:
            m = _HEADER.match(line)
            if m:
                skipping = _is_ours(m.group(1), name)
        if not skipping:
            out.append(line)
    result = "".join(out)
    return re.sub(r"\n{3,}", "\n\n", result)


def _toml_str(value: str) -> str:
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def server_block(name: str, url: str, key: str | None, env_var: str | None) -> str:
    lines = [
        f"[mcp_servers.{name}]",
        f"url = {_toml_str(url)}",
    ]
    if env_var:
        lines.append(f"bearer_token_env_var = {_toml_str(env_var)}")
    else:
        lines.append(f"http_headers = {{ Authorization = {_toml_str('Bearer ' + (key or ''))} }}")
    lines += [
        f"startup_timeout_sec = {STARTUP_TIMEOUT_SEC}",
        f"tool_timeout_sec = {TOOL_TIMEOUT_SEC}",
    ]
    return "\n".join(lines) + "\n"


def _check(text: str) -> None:
    try:
        import tomllib
    except ModuleNotFoundError:  # Python < 3.11: se guarda sin comprobar
        return
    tomllib.loads(text)


def _write(path: str, text: str) -> None:
    directory = os.path.dirname(path) or "."
    os.makedirs(directory, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=directory, prefix=".config.toml.")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        # Lleva una credencial: sólo la persona la puede leer.
        os.chmod(tmp, 0o600)
        os.replace(tmp, path)
    except BaseException:
        os.unlink(tmp)
        raise


def _read(path: str) -> str:
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as f:
        return f.read()


def cmd_set(path: str, name: str, url: str, env_var: str | None) -> int:
    key = os.environ.get("NAPPAI_KEY", "")
    if not env_var and not key:
        print("[nappai] no NAPPAI_KEY in the environment", file=sys.stderr)
        return 78
    text = strip_server(_read(path), name).rstrip("\n")
    text = (text + "\n\n" if text else "") + server_block(name, url, key, env_var)
    try:
        _check(text)
    except Exception as exc:  # noqa: BLE001 — cualquier error de parseo deja el fichero como estaba
        print(f"[nappai] the resulting config.toml wouldn't parse ({exc}); left it alone", file=sys.stderr)
        return 70
    _write(path, text)
    return 0


def cmd_remove(path: str, name: str) -> int:
    before = _read(path)
    after = strip_server(before, name)
    if after == before:
        return 1
    _write(path, after)
    return 0


def cmd_show(path: str, name: str) -> int:
    """La entrada, con la credencial tapada. Para el status."""
    try:
        import tomllib
    except ModuleNotFoundError:
        print("  (python 3.11+ needed to read config.toml)")
        return 0
    try:
        data = tomllib.loads(_read(path))
    except Exception as exc:  # noqa: BLE001
        print(f"  config.toml doesn't parse: {exc}")
        return 2
    entry = (data.get("mcp_servers") or {}).get(name)
    if not entry:
        return 1
    for k, v in entry.items():
        if k == "http_headers" and isinstance(v, dict):
            v = {h: (val[:7] + "[hidden]" if isinstance(val, str) and val.startswith("Bearer ") else "[hidden]") for h, val in v.items()}
        print(f"  {k} = {v}")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) < 3:
        print(__doc__, file=sys.stderr)
        return 64
    action, path, name = argv[0], argv[1], argv[2]
    if action == "set":
        if len(argv) < 4:
            return 64
        env_var = None
        if "--env-var" in argv:
            i = argv.index("--env-var")
            env_var = argv[i + 1] if i + 1 < len(argv) else "NAPPAI_API_KEY"
        return cmd_set(path, name, argv[3], env_var)
    if action == "remove":
        return cmd_remove(path, name)
    if action == "show":
        return cmd_show(path, name)
    return 64


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
