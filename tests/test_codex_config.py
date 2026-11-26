"""Pruebas del editor de config.toml: python3 tests/test_codex_config.py"""

import os
import sys
import tempfile
import tomllib

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "plugins", "nappai", "skills", "nappai-connect", "scripts"))
import codex_config as cc  # noqa: E402

PREVIO = """# mi configuración
model = "gpt-5"

[mcp_servers.otro]
url = "https://otro/mcp"

[mcp_servers.nappai]
url = "https://viejo/flow-editor-mcp/mcp"
http_headers = { Authorization = "Bearer vieja" }

[mcp_servers.nappai.env]
X = "1"

[[skills.config]]
path = "/a"

[profiles.x]
model = "o3"
"""


def _fichero(texto: str) -> str:
    fd, path = tempfile.mkstemp(suffix=".toml")
    with os.fdopen(fd, "w") as f:
        f.write(texto)
    return path


def test_set_reemplaza_y_conserva_lo_demas():
    path = _fichero(PREVIO)
    os.environ["NAPPAI_KEY"] = 'sk-nap-a+b/c="d'
    assert cc.cmd_set(path, "nappai", "http://localhost:5163/flow-editor-mcp/mcp", None) == 0
    texto = open(path).read()
    datos = tomllib.loads(texto)
    entrada = datos["mcp_servers"]["nappai"]
    assert entrada["url"] == "http://localhost:5163/flow-editor-mcp/mcp"
    assert entrada["http_headers"]["Authorization"] == 'Bearer sk-nap-a+b/c="d'
    assert entrada["tool_timeout_sec"] == 600
    assert "env" not in entrada  # la subtabla vieja se fue con la tabla
    assert datos["mcp_servers"]["otro"]["url"] == "https://otro/mcp"
    assert datos["skills"]["config"] == [{"path": "/a"}]  # el array de tablas sigue
    assert datos["profiles"]["x"]["model"] == "o3"
    assert "# mi configuración" in texto
    assert texto.count("[mcp_servers.nappai]") == 1
    assert oct(os.stat(path).st_mode & 0o777) == "0o600"


def test_set_con_variable_no_guarda_la_key():
    path = _fichero("")
    os.environ["NAPPAI_KEY"] = "secreta"
    assert cc.cmd_set(path, "nappai", "https://h/flow-editor-mcp/mcp", "NAPPAI_API_KEY") == 0
    texto = open(path).read()
    assert "secreta" not in texto
    assert tomllib.loads(texto)["mcp_servers"]["nappai"]["bearer_token_env_var"] == "NAPPAI_API_KEY"


def test_remove():
    path = _fichero(PREVIO)
    assert cc.cmd_remove(path, "nappai") == 0
    datos = tomllib.loads(open(path).read())
    assert "nappai" not in datos["mcp_servers"]
    assert datos["skills"]["config"] == [{"path": "/a"}]
    assert cc.cmd_remove(path, "nappai") == 1  # ya no estaba


def test_comillas_en_la_cabecera():
    path = _fichero('[mcp_servers."nappai"]\nurl = "x"\n')
    assert cc.cmd_remove(path, "nappai") == 0
    assert "nappai" not in open(path).read()


if __name__ == "__main__":
    for nombre, f in list(globals().items()):
        if nombre.startswith("test_"):
            f()
            print("ok", nombre)
