# Plugin de NappAI para Codex

Trae a [Codex](https://github.com/openai/codex) las skills con las que el asistente de NappAI
construye flujos —planificar, investigar el catálogo, construir y arreglar, y además migrar desde
n8n, Make o Zapier, montar un RAG o un agente de voz y llevar la cuenta— y los scripts para
conectar el MCP de la plataforma, que es lo que convierte esas instrucciones en cambios reales
sobre un lienzo.

Es el hermano de [`nappai-plugin`](https://github.com/nappai-dev/nappai-plugin) (Claude Code) y de
[`nappai-opencode-plugin`](https://github.com/nappai-dev/nappai-opencode-plugin) (OpenCode):
las mismas skills, empaquetadas como un plugin de Codex.

Probado con Codex CLI 0.166.

## Instalar

```sh
codex plugin marketplace add nappai-dev/nappai-codex-plugin
codex plugin add nappai@napptilus
```

El repositorio es privado: el `marketplace add` clona con tus credenciales de git (`gh auth
login`, o una clave SSH con acceso a `nappai-dev`).

Para actualizar: `codex plugin marketplace upgrade napptilus` y vuelve a ejecutar el
`codex plugin add`.

## Poner en marcha

El plugin trae las skills; las tools vienen del **servidor MCP** de tu despliegue, que hay que
registrar una vez con tu **API key de plataforma** —la misma con la que se llaman los flujos por
API, no un token de sesión—.

**1. Deja la key en un fichero que sólo tú puedas leer** (en tu terminal, no en el chat):

```sh
mkdir -p ~/.nappai
printf '%s' 'PEGA_TU_API_KEY' > ~/.nappai/api-key
chmod 600 ~/.nappai/api-key
```

Si ya usas el plugin de Claude Code, ese fichero ya existe. El `printf` en vez de `echo` es a
propósito: con `echo` el fichero se queda con un salto de línea al final y la cabecera saldría con
ese salto dentro, lo que da un 401 que no se parece en nada a la causa.

**2. Pídeselo a Codex**: «conecta NappAI con `https://<host>/flow-editor-mcp/mcp`». La skill
`nappai-connect` comprueba la key contra el servidor **antes** de guardarla y escribe la entrada
en `~/.codex/config.toml`. O hazlo tú:

```sh
bash ~/.codex/plugins/cache/napptilus/nappai/*/skills/nappai-connect/scripts/connect.sh \
  https://<host>/flow-editor-mcp/mcp
```

(en desarrollo, `http://localhost:5163/flow-editor-mcp/mcp`).

**3. Abre una sesión nueva de Codex.** `/mcp` debe listar `nappai` con sus tools.

### A mano, sin scripts

Es una tabla en `~/.codex/config.toml`:

```toml
[mcp_servers.nappai]
url = "https://<host>/flow-editor-mcp/mcp"
http_headers = { Authorization = "Bearer PEGA_TU_API_KEY" }
startup_timeout_sec = 30
tool_timeout_sec = 600
```

Con la key dentro, ese fichero debe quedar con permisos 600. Si prefieres no guardarla, cambia
`http_headers` por `bearer_token_env_var = "NAPPAI_API_KEY"` y exporta esa variable en cada
terminal desde la que abras Codex (`connect.sh --env-var <url>` lo deja así).

**El `tool_timeout_sec` de 10 minutos importa.** Aplicar un flujo grande o ejecutarlo puede
tardar más que el minuto que Codex espera por defecto: sin él, la llamada falla aunque el
servidor la termine bien.

**No escribas la key en el chat**: lo que se teclea ahí queda en la transcripción de la
conversación y viaja al modelo en cada turno.

### Que no pregunte en cada tool

Codex pide aprobación para cada llamada a una tool MCP, y construir un flujo son decenas. Si
confías en el servidor, añade a la tabla:

```toml
default_tools_approval_mode = "approve"   # auto | prompt | writes | approve
```

Lo que toca servicios reales (ejecutar un flujo, aplicar o validar una credencial, cambiar la
cuenta) lo sigue frenando el propio MCP: la primera llamada vuelve sin hacer nada y el asistente
te pregunta antes de repetirla con `authorized=true`. En `codex exec` (sin nadie que apruebe) sin
esta línea las tools de NappAI se rechazan todas.

## Qué trae

| Skill | Cuándo entra |
|---|---|
| `nappai-codex` | Primero: cómo se trabaja con NappAI desde Codex y cómo se traducen aquí las tools que nombran las demás |
| `nappai-connect` | Conectar, comprobar (`status.sh`) o desconectar (`disconnect.sh`) el MCP |
| `nappai-plan` | Convierte el encargo en un plan y pide conformidad antes de tocar el lienzo |
| `nappai-researcher` | Averiguar qué componente existe o qué espera de verdad una API |
| `nappai-flow-builder` | Montar y configurar: topología, campos, `operation`, código y prompts |
| `nappai-fixer` | El flujo ya está montado y falla: ejecutar, leer la traza y corregir |
| `nappai-importar` | Traer un flujo de n8n, Make o Zapier |
| `nappai-rag` | Un agente que responde desde documentos |
| `nappai-voz` | Agentes de voz: llamadas, centralitas, publicarlos y probarlos |
| `nappai-plataforma` | La cuenta fuera del lienzo: API keys, equipo, consumo, credenciales, entornos |

Codex no tiene comandos de plugin como los `/nappai:*` de Claude Code: conectar, comprobar y
desconectar son la skill `nappai-connect` y sus tres scripts.

## Desinstalar

```sh
bash ~/.codex/plugins/cache/napptilus/nappai/*/skills/nappai-connect/scripts/disconnect.sh   # el servidor
codex plugin remove nappai@napptilus                    # el plugin
codex plugin marketplace remove napptilus               # el marketplace
rm ~/.nappai/api-key                                    # la key, si no la usa otro plugin
```

---

## Para quien mantiene esto

| | |
|---|---|
| `.agents/plugins/marketplace.json` | El marketplace `napptilus` con un solo plugin |
| `plugins/nappai/.codex-plugin/plugin.json` | La ficha del plugin. **El único sitio** donde se toca la versión |
| `plugins/nappai/skills/nappai-codex/` | Propia: la traducción a Codex y el orden de trabajo (adaptada del manual del arnés Codex del asistente, `deploy/arnes/agente/skills/codex/MANUAL.md` del AI-backend) |
| `plugins/nappai/skills/nappai-connect/` | Propia: conexión, con los scripts dentro |
| `plugins/nappai/skills/nappai-*` (el resto) | **Copiadas**, no se editan aquí |
| `FUENTE.json` | De qué commit de `nappai-plugin` salieron las copiadas |
| `sincroniza.py` | Las trae de nuevo |
| `tests/` | `python3 tests/test_codex_config.py` |

*La superficie de cara al usuario —descripciones de las skills de conexión, mensajes de los
scripts— está en inglés; los comentarios de mantenimiento, en español.*

Las skills **no se escriben aquí**: viven en `.claude/skills/` del AI-backend y las publica
`nappai-plugin`. Para traer una versión nueva:

```sh
python3 sincroniza.py ../nappai-plugin --ref develop
# sube "version" en plugins/nappai/.codex-plugin/plugin.json
git add -A && git commit && git push
```

`sincroniza.py` copia con `git archive` del commit pedido, nunca lo que haya sin commitear en ese
checkout. Sin subir la versión, Codex no entrega el contenido nuevo a quien ya lo tiene.
