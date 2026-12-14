# Roles: who does what

Every role is one line in `bin/team.sh`: a **persona** (how the bot behaves, from `opencode/agent/*.md`)
plus a **model** (who thinks). Same brief format for all of them, same `--gate`, same report.
Model names below are the ones we used in December 2026; providers rename them often, so edit the
`case` in `bin/team.sh` to match what your accounts offer.

Cost tiers: **free** = no money, rate-limited · **sub** = flat monthly subscription quota · **paid** = per token.

## Personas (the "job description")

| Persona | Can edit files? | What it is for | What it must NOT do |
|---|---|---|---|
| `programador` | yes | Implements a bounded change: exact files and lines, minimal diff, runs the gate | Refactor, rename, touch files outside the order |
| `investigador` | no | Reads huge code, logs or disassembly, returns hypotheses with `file:line` evidence | Edit anything, guess without evidence |
| `revisor` | no | Audits someone else's diff: real bugs, missing cases, broken gates | Review its own work, nitpick style |
| `disenador` | yes | UI, CSS, canvas pixel art, dashboards, small web pages | Change app logic |
| `rapido` | yes | Mechanical volume: translate, shorten, extract, rename, tables, tiny scripts | Anything that needs judgment |
| `local` | yes | Tiny offline jobs on your own GPU: summarize, classify, a regex, one function | Long context, multi-file work |

Shared rules for all personas live in `opencode/AGENTS.md` (secrets, scope, report format, `STOP:` on fatal errors).

## Roles (persona + model)

### Coders (persona `programador`)
| Role | Model | Tier | Strong at | Use when |
|---|---|---|---|---|
| `code` | DeepSeek V4.1 Flash (OpenCode Go) | sub | Fast, cheap, solid C/Python/JS | Default for any bounded fix |
| `multi` / `code2` | GLM-5.3 (OpenCode Go) | sub | Diffs across several files | Change spans 2-5 files |
| `pro` / `proapi` | DeepSeek V4 Pro (direct API) | paid | Hard reasoning, tricky bugs | Flash and GLM both failed; capped by `DS_CAP_USD` |
| `codeapi` | DeepSeek Flash (direct API) | paid | Same as `code` | Only when the subscription quota is gone |
| `kimi31` | Kimi K3.1 Pro | sub | Long hard tasks | Explicit only |
| `minimax` | MiniMax M4 (1M context) | sub | Giant logs, disassembly dumps | Input too big for others |
| `grok` | Grok 4.7 | sub | Second opinion on code | Explicit only |
| `gpro` | Gemini Hydrogen xhigh (Google AI Pro) | sub | Strong coder, big context | Escalation, Gemini quota first |
| `gemini` | Gemini Carbon high (Google AI Pro) | sub | Everyday coding and docs | First choice when you have AI Pro |
| `gorch` | Gemini Pro orchestrator | sub | Long multi-step jobs | Task needs many steps on its own |
| `nvk` `nvmm` `nvglm` | Kimi / MiniMax / GLM on NVIDIA NIM | free | Same models, free endpoint | Free key from build.nvidia.com |
| `ember` `mimo` `nemo` `seag` `savant` `hy4` `flint` `iceman` | OpenCode Zen `*-free` models | free | Varies, all decent for small fixes | Zero budget; rotate when one is rate-limited |
| `libre` | first free model of `FREE_CHAIN` | free | Auto-fallback to the next free model on quota errors | Fire-and-forget cheap work |
| `claude2` | Claude Code, second account | sub | The hardest code, full skills/plugins | Lead is busy or task is very hard |
| `cds` | Claude Code running on DeepSeek API | paid | Claude Code tooling + skills, DeepSeek price | Want Claude Code workflow cheaply |
| `cfree` | Claude Code on OpenRouter `:free` models | free | Claude Code tooling, free models | Experiments, zero budget |
| `hermes` | Hermes Agent (Nous) one-shot | paid | Independent agent, own tools | Different agent framework as a cross-check |
| `local` | Qwen 3.5 4B via llama.cpp | free | Offline, private | Data that must never leave the machine |

### Researchers (persona `investigador`, read-only)
`ds` (DeepSeek Flash), `free` (DeepSeek free on Zen), `emberi`, `groki`, `minimaxi`.
Use them to find *where* and *why* before a coder touches anything. Their gate is a script that checks
every cited `file:line` exists.

### Reviewers
`review` (GLM-5.3, persona `revisor`) and `gneon` (Gemini Neon xhigh, second opinion).
Rule: **the reviewer is never the producer.** If `gemini` wrote it, `review` or `gneon` checks it.

### Fast / design
`fast` (GLM-5.3 Flash, persona `rapido`) for mechanical bulk; `design` (GLM-5.3) and `kimi3` (Kimi K3) for UI.

## The lead (head of the team)

The lead is whichever agent you talk to: Claude Code, Codex, Gemini CLI, Cursor, or you in a terminal.
The lead **decides, writes the brief, launches roles in parallel, reads the diff, runs the real test, reports**.
The lead does not need to write code. See `skills/crew-lead/SKILL.md`.

## Picking a role in 10 seconds

1. Don't know where the bug is → `ds` or `free` (research).
2. One file, clear fix → `gemini` or `code`.
3. Several files → `multi`.
4. Two coders failed → `gpro`, then `pro`, then `claude2`.
5. Bulk text/rename → `fast` or `libre`.
6. Private data → `local` only.
7. Any diff before merge → `review` or `gneon` (not the author).
