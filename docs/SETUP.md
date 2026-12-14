# Setup guide

Everything here runs on Windows (Git Bash), Linux and macOS. You need bash, Node 18+ and at least one AI provider.

## 1. Install the tools you want

| Tool | Needed for | Install |
|---|---|---|
| OpenCode | `team.sh` roles (the crew) | https://opencode.ai |
| Claude Code | lead, and roles `claude2` / `cds` / `cfree` | https://claude.com/claude-code |
| Gemini CLI | role `gemini` | https://github.com/google-gemini/gemini-cli |
| Hermes Agent | role `hermes` | https://github.com/NousResearch/hermes-agent |
| llama.cpp + a GGUF | role `local` (offline) | https://github.com/ggml-org/llama.cpp |
| Electron | `float/` mini window (optional) | `npm i -g electron` |

You do not need all of them. One provider plus OpenCode is enough to start.

## 2. Keys: environment only

```bash
cp .env.example .env      # git-ignored
# edit .env, then load it in every shell that runs the crew:
set -a; . ./.env; set +a
```

On Windows you can set them once as user environment variables instead (System > Environment Variables).
Never paste a key into `opencode.json`, a brief, `CONTEXT.md` or a commit. See [SECURITY.md](../SECURITY.md).

| Variable | Used by |
|---|---|
| `AIKIT_HOME` | all scripts: where this kit lives (defaults to the repo root) |
| `AIKIT_PROJECT` | `float/`: the project folder shown in the mini window |
| `DEEPSEEK_API_KEY` | DeepSeek roles, `cds.sh`, `office/quota.js` (balance) |
| `OPENROUTER_API_KEY` | `cfree.sh`, `hermes.sh`, free roles |
| `NVIDIA_API_KEY` | NVIDIA NIM roles (`{env:NVIDIA_API_KEY}` in opencode.json) |
| `GEMINI_API_KEY` | Gemini CLI if you don't log in with a Google account |
| `DS_CAP_USD` | daily paid-spend cap, default 0.50 |

## 3. The crew: OpenCode personas

```bash
mkdir -p ~/.config/opencode
cp -r opencode/agent ~/.config/opencode/
cp opencode/AGENTS.md ~/.config/opencode/AGENTS.md
# merge opencode/opencode.json into ~/.config/opencode/opencode.json (providers + models)
```

- `AGENTS.md` = rules every bot gets (report format, never push, never send secrets).
- `agent/*.md` = one persona per role. The front matter sets `model`, `steps` (hard cap) and `permission`.
  Change `model:` to whatever provider you have. Example: point `programador` at `deepseek/deepseek-chat`.

Roles in `bin/team.sh` map to these personas (`code` = programador, `review` = revisor, `research` = investigador,
`fast` = rapido, `design` = disenador). Run `bin/team.sh list` to see the table on your machine.

## 4. Pick your lead

The lead only needs a shell. It writes a brief, runs `team.sh`, reads `git diff`, runs the real test.

**Claude Code as lead.** Put this in your project's `CLAUDE.md`:

```md
You are the lead. You do not write code. For every code change:
1. Copy a template from $AIKIT_HOME/briefs/templates/ and fill in exact files:lines, the goal and a success check.
2. Run: bash $AIKIT_HOME/bin/team.sh code --gate "<check>" <brief.md> <project dir>
3. Read the diff. Run the real test. Send it back with --seguir <task> if it is wrong.
4. Reviewer is never the producer: review with `team.sh review`.
```

**Any other agent as lead** (Codex, Gemini CLI, OpenCode, Cursor, Aider): put the same text in its instruction file
(`AGENTS.md`, `GEMINI.md`, `.cursorrules`...). The kit is just shell commands; nothing in it is Claude-specific.

**No AI lead at all:** you write the brief and run `team.sh` yourself. The gate still protects you.

## 5. Briefs and gates

```bash
cp briefs/templates/code.md briefs/fix_login.md
$EDITOR briefs/fix_login.md        # FILES: src/auth.js:40-80 ; GOAL ; CHECK
bin/team.sh code --gate "npm test -- auth" briefs/fix_login.md ~/src/myapp
bin/team.sh code --seguir fix_login briefs/followup.md ~/src/myapp   # same session, keeps context
bin/team.sh review briefs/review_login.md ~/src/myapp                # different model reviews
```

- Gate fails: the bot gets the error and retries in the same session. Still failing: `ESCALATE`, the lead takes over.
- Add a `CONTEXT.md` (~100 lines) at the project root: code map, build/test commands, what's already ruled out.
  It is prepended to every first message, so bots stop exploring.

## 6. Skills and plugins for each AI

| AI | Where skills live | How |
|---|---|---|
| Claude Code (lead or `claude2`/`cds`/`cfree`) | `~/.claude/skills/<name>/SKILL.md` or `<project>/.claude/skills/` | `/plugin` to install marketplaces; skills load by description |
| OpenCode crew | `<project>/.claude/skills/` and `~/.config/opencode/` | personas tell bots to load the skills a brief names with the `skill` tool |
| Gemini CLI | `GEMINI.md`, extensions in `~/.gemini/extensions` | `gemini extensions install <url>` |
| MCP servers (any of the above) | each tool's MCP config | add the same server to the lead and to OpenCode's `mcp` block |

Tip: write a skill once as `SKILL.md` in the project's `.claude/skills/`. Claude Code and OpenCode both read it, and
the brief can say "load skill X" so every bot works the same way.

## 7. The office

```bash
open office/index.html          # or double-click; it polls events.js every 3 s
node office/say.js claude task fix_login en_curso "auth bug"
node office/say.js claude task fix_login hecha "merged"
node office/quota.js            # DeepSeek balance and today's spend (needs DEEPSEEK_API_KEY)
```

`team.sh` posts to the office by itself. Optional always-on-top window: `cd float && electron .`
(Windows shortcut: `float/make_shortcut.ps1`).

## Troubleshooting

- **Bot hangs forever:** OpenCode must get `< /dev/null` (team.sh does this). Run it through team.sh.
- **401 from NVIDIA/OpenRouter:** the variable is not exported in the shell that started OpenCode.
- **Bot explores the whole repo:** your brief lacks file:line ranges, or `CONTEXT.md` is missing.
