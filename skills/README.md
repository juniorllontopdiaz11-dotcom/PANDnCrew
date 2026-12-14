# Skills

A skill is a folder with a `SKILL.md`: a short playbook an agent loads when the task matches its
`description`. They are plain markdown, so every AI in the crew can use them.

## Ours (in this repo, MIT)

| Skill | What it gives the agent |
|---|---|
| [`crew-lead`](crew-lead/SKILL.md) | The lead's loop: locate, brief, gate, launch in parallel, review, verify, report; escalation ladder |
| [`write-brief`](write-brief/SKILL.md) | How to fill a brief template so a bot succeeds on the first try |
| [`design-gate`](design-gate/SKILL.md) | How to write the `--gate` check for code, UI, research and docs |
| [`review-diff`](review-diff/SKILL.md) | Reviewer checklist and 10-line verdict format |
| [`crew-security`](crew-security/SKILL.md) | Keys, least privilege, prompt injection, spend caps, pre-publish scan |

## Install ours

| Agent | Where skills go |
|---|---|
| Claude Code | `cp -r skills/* ~/.claude/skills/` (all projects) or `.claude/skills/` (one project) |
| OpenCode | Copy the folders next to your config and point to them from `AGENTS.md` (`Read skills/crew-lead/SKILL.md before delegating`). Recent OpenCode versions also load `SKILL.md` folders on their own; check your version's docs. |
| Gemini CLI / agy | Reference them from `GEMINI.md` the same way |
| Codex / Cursor / others | Reference them from `AGENTS.md` or the tool's rules file |

## Third-party skills and plugins we use (not included here: install from their authors)

These are other people's work. We only link them; licenses and updates are theirs.
Read the source before installing anything (see `crew-security`).

| Name | Link | What it adds | Install (Claude Code) |
|---|---|---|---|
| Anthropic Agent Skills | https://github.com/anthropics/skills | `skill-creator`, `mcp-builder`, `webapp-testing`, docx/pdf/pptx/xlsx, frontend design | `/plugin marketplace add anthropics/skills` then `/plugin install document-skills@anthropic-agent-skills` and `/plugin install example-skills@anthropic-agent-skills` |
| Claude Code official plugins | https://github.com/anthropics/claude-plugins-official | `code-review`, `commit-commands`, `feature-dev`, `hookify`, `frontend-design`, `context7`, LSPs | `/plugin install <name>@claude-plugins-official` (marketplace is built in; else `/plugin marketplace add anthropics/claude-plugins-official`) |
| Superpowers | https://github.com/obra/superpowers | Brainstorm, write plans, TDD, systematic debugging, parallel subagents, verification before "done" | `/plugin install superpowers@claude-plugins-official` |
| Matt Pocock skills | https://github.com/mattpocock/skills | `diagnosing-bugs`, `tdd`, `writing-for-agents`, `grill-me`, `to-spec`, `triage`, codebase design | Clone and copy the folders into `~/.claude/skills/` (see its README) |
| Caveman | https://github.com/JuliusBrussee/caveman | Terse output mode that cuts tokens on long sessions | `/plugin marketplace add JuliusBrussee/caveman` then `/plugin install caveman@caveman` |
| Ponytail | https://github.com/DietrichGebert/ponytail | "Lazy senior dev" mode: shortest working diff, no over-engineering | `/plugin marketplace add DietrichGebert/ponytail` then `/plugin install ponytail@ponytail` |
| Easier Life Skills | https://github.com/dan323/easier-life-skills | `code-audit`, `dependency-audit`, `docs`, `find-skills`, `memplan` | `/plugin marketplace add dan323/easier-life-skills` then `/plugin install <name>@easier-life-skills` |
| Handoff | https://github.com/willseltzer/claude-handoff | Write and resume session handoffs when context runs out | `/plugin marketplace add willseltzer/claude-handoff` then `/plugin install handoff@handoff-marketplace` |
| OpenCode | https://github.com/anomalyco/opencode | The agent runtime most roles run on | See its README |

Marketplace and plugin names are the ones we had installed in December 2026; if a command fails,
run `/plugin` and browse the marketplace to see the current names.

## Give skills to every AI in the crew

- **Lead (Claude Code)**: install skills and plugins as above; put the crew rules in your `CLAUDE.md`.
- **OpenCode roles**: shared rules in `opencode/AGENTS.md`; per-persona rules in `opencode/agent/*.md`.
  Add a line there that tells the persona which `SKILL.md` to read for its job
  (`programador` reads `write-brief` + `design-gate`; `revisor` reads `review-diff`).
- **Claude Code sub-roles (`claude2`, `cds`, `cfree`)**: they read `~/.claude/skills` of the account they run
  under, so they get the same skills and plugins as the lead.
- **MCP servers**: off by default in `opencode/opencode.json`. Enable one at a time, after reading its code.
