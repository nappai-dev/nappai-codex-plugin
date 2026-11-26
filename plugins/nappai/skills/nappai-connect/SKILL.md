---
name: nappai-connect
description: Connect Codex to the NappAI MCP server with a platform API key, check that it answers, or disconnect it. Use it when the user asks how to connect, set up or register NappAI, where to put their API key, when the nappai_* tools are missing, or when a NappAI tool fails with 401.
---

# Connect Codex to NappAI

The NappAI skills describe work that is done with the `nappai_*` tools of the platform's MCP
server. Without that server registered there are no tools and the work **can't be done by hand**:
don't try. This skill registers it.

The scripts are in the `scripts/` folder next to this `SKILL.md`.

## What you need from the user

**The MCP URL** of their deployment; it ends in `/flow-editor-mcp/mcp` (for example
`https://<host>/flow-editor-mcp/mcp`, or `http://localhost:5163/flow-editor-mcp/mcp` in local
development). If they haven't said it, ask — don't guess it and don't use an example one.

**A platform API key** — the one used to call flows over the API, not a session token — left by
them in a file only they can read. Give them these three lines to run **in their terminal**:

```sh
mkdir -p ~/.nappai
printf '%s' 'YOUR_API_KEY' > ~/.nappai/api-key
chmod 600 ~/.nappai/api-key
```

(`printf` and not `echo`: `echo` leaves a newline at the end and the header would carry it, which
gives a 401 that looks nothing like the cause.) If they use the NappAI plugin for Claude Code they
already have that file.

## Never ask for the key in the chat

**Don't ask them to paste the API key here, and if they do paste it, don't repeat it and don't
put it in any command.** What is typed in the chat stays in the conversation transcript and is
sent to the model on every turn.

## Connect

```sh
bash <this skill's folder>/scripts/connect.sh <MCP URL>
```

It checks the key against the server **before** saving anything, and then writes the
`[mcp_servers.nappai]` table into `~/.codex/config.toml` (mode 600) with the key in its
`Authorization` header and a 600 s tool timeout — applying a big flow or running it can take
longer than Codex's default. Running it again **replaces** the entry: that's how a rotated key or
a different deployment is set.

If they'd rather not have the key in `config.toml`, `connect.sh --env-var <URL>` makes the entry
read it from `NAPPAI_API_KEY`, which then has to be exported in every shell Codex is opened from.

Writing `~/.codex/config.toml` is outside the workspace: Codex will ask for approval to run it.

| It says | What it means |
|---|---|
| `server "nappai" registered` | Done. Tell them to **start a new Codex session**; the tools appear there |
| `The MCP rejected the credential` | Wrong key for that deployment, or a session token instead of a platform key |
| `Couldn't reach …` | The URL doesn't answer; if it's internal, they need the VPN |
| `I can't find your platform API key` | No key file — give them the three lines above |

## If every NappAI tool call is rejected or asks for approval

Codex asks for approval on each MCP tool call (and in `codex exec` rejects them). If the user
trusts the server, they can add `default_tools_approval_mode = "approve"` to the
`[mcp_servers.nappai]` table in `~/.codex/config.toml`. Tell them; don't change it yourself. The
NappAI server still holds back anything that touches a real service until it's called again with
`authorized=true`, which you only do after the user says yes.

## Check

```sh
bash <this skill's folder>/scripts/status.sh
```

Shows whether the plugin is installed, the server entry (with the key hidden), whether the server
answers and how many tools it publishes (there should be about a dozen `nappai_*`).

## Disconnect

```sh
bash <this skill's folder>/scripts/disconnect.sh
```

Takes the entry out of `config.toml`. It doesn't delete `~/.nappai/api-key`.
