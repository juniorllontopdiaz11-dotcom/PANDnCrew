# PANDnCrew — one lead AI, a whole team of cheap ones, and an office you can watch

**Claude Code (or any agent you like) plans and checks. DeepSeek, GLM, Kimi, Gemini, Grok, NVIDIA NIM, OpenRouter free models and a local llama.cpp model write the code. A pixel-art office shows who is working on what, live, in a top-down view or a retro isometric "virtual hotel" view (Habbo-style rooms).**

`multi-agent` · `AI coding team` · `agent orchestration` · `Claude Code subagents` · `OpenCode` · `DeepSeek` · `Gemini CLI` · `free LLM` · `cheap AI coding` · `pixel art office` · `isometric` · `Habbo-style` · `agent dashboard` · `skills` · `MCP`

This is the exact setup we used to port PS Vita, PS3 and Switch games to Android
([PANDnV](https://github.com/juniorllontopdiaz11-dotcom/PANDnV), [PANDn3](https://github.com/juniorllontopdiaz11-dotcom/PANDn3),
[Mitch1](https://github.com/juniorllontopdiaz11-dotcom/Mitch1)): hundreds of bounded coding tasks, most of them for cents or free.

![office](office/preview.png)

Isometric "virtual hotel" view (`office/index.html?view=iso` or the **iso** button), original pixel art drawn in code:

![isometric office](office/preview_iso.png)

## Why

Frontier models are great at judgment and expensive at typing. Cheap models are great at typing and bad at judgment.
So split it:

| Who | Does | Cost |
|---|---|---|
| **Lead** (Claude Code, or any agent with a shell) | decides, writes a short brief, reviews the diff, runs the real test | the expensive tokens, spent only on thinking |
| **Crew** (`bin/team.sh <role>`) | reads only the lines the brief names, edits, builds, reports in ≤10 lines | cents, or free tiers |
| **Gate** (`--gate "<cmd>"`) | runs your check after the bot; on failure the bot gets the error back in the same session | free |

Nothing a bot returns counts as done until the gate passes and the lead has read the diff.

## What is inside

```
bin/team.sh          one router: team.sh <role> [--gate cmd] [--seguir task] brief.md [dir]
bin/team_lib.js      session reuse, spend cap, trace, office updates
bin/gemini.sh        Gemini CLI one-shot     bin/cds.sh    Claude Code on DeepSeek's API
bin/cfree.sh         Claude Code on OpenRouter :free models (falls through a chain)
bin/claude2.sh       a second Claude Code profile as a subordinate coder
bin/hermes.sh        Nous Hermes Agent        bin/local.sh  local llama.cpp model, no cloud
bin/worker.sh        bare OpenCode one-shot
opencode/            the crew's personas (programmer, reviewer, investigator, designer, fast, local) + shared rules
briefs/templates/    approved brief templates: code, review, investigate, translate
skills/              crew-lead, write-brief, design-gate, review-diff, crew-security + links to third-party skills
docs/ROLES.md        every role: model, cost tier, what it is good at, when to use it
office/              pixel-art office (open index.html; ?view=iso for the isometric hotel view), say.js, quota.js
float/               optional always-on-top mini office window (Electron)
```

## Quick start (5 minutes)

1. Install [OpenCode](https://opencode.ai) and Node 18+. Optional: Claude Code, Gemini CLI, llama.cpp.
2. Clone and point the kit at itself:
   ```bash
   git clone https://github.com/juniorllontopdiaz11-dotcom/PANDnCrew && cd PANDnCrew
   export AIKIT_HOME="$PWD"
   cp .env.example .env   # fill in ONLY the providers you use; .env is git-ignored
   ```
3. Copy the personas: `cp -r opencode/agent opencode/AGENTS.md ~/.config/opencode/` and merge `opencode/opencode.json` into yours.
4. First order:
   ```bash
   bin/team.sh code --gate "npm test" briefs/templates/code.md ./my-project
   ```
5. Open `office/index.html` and watch the crew move.

Full guide, including how to make **any** agent the lead: [docs/SETUP.md](docs/SETUP.md).
Security model (please read before adding keys): [SECURITY.md](SECURITY.md).

## The crew and its skills

- **[docs/ROLES.md](docs/ROLES.md)**: 30+ roles. Coders, read-only researchers, reviewers, designers, a fast lane,
  a local offline model, and Claude Code sub-roles. Each one lists its model, its cost (free / subscription / paid),
  what it does well and when to pick it. Includes an escalation ladder.
- **[skills/](skills/README.md)**: our own playbooks (lead loop, briefs, gates, review, security) plus links and
  install commands for the third-party skills and plugins we run (Anthropic skills, Superpowers, Matt Pocock's
  skills, Caveman, Ponytail and others). Credit and licenses stay with their authors.

## The rules that made it work

- **The brief names exact files and line ranges.** Bots that explore burn tokens; bots that read 40 lines don't.
- **Every order has a gate.** No checkable success criterion, no order.
- **The reviewer is never the producer.** Different model, different role.
- **`CONTEXT.md` per project** (~100 lines: code map, knobs, what's ruled out). team.sh prepends it, so the cached prefix is cheap.
- **Follow-ups reuse the session** (`--seguir <task>`): the bot keeps what it already read.
- **Daily spend cap** (`DS_CAP_USD`): paid roles fall back to free ones at the cap.

## License

MIT. No keys, accounts or personal data ship with this repo; you bring your own, and they stay in your `.env`.

*Español:* kit para orquestar un equipo de IAs baratas o gratis con una IA líder (Claude Code u otra) que decide y verifica, más una oficina pixel-art para ver el trabajo en vivo. Guía en `docs/SETUP.md`.
