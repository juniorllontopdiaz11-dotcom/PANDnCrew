# Security model

This kit drives several AI services with **your** API keys and **your** accounts. The rules below are how we
keep them out of git, out of prompts and out of other people's hands. Follow them before adding a single key.

## 1. Keys live in the environment, never in files you commit

- Every script reads keys from environment variables only: `DEEPSEEK_API_KEY`, `OPENROUTER_API_KEY`,
  `NVIDIA_API_KEY`, `GEMINI_API_KEY`, `ANTHROPIC_API_KEY` (only if you use it). See `.env.example`.
- `opencode/opencode.json` references them as `{env:NAME}`. Never paste a literal key there.
- `.env`, `*.credentials.json`, session folders, logs, spend files and the office event log are in `.gitignore`.
- The scripts never print a key. `cds.sh`/`cfree.sh` only test that the variable is non-empty.

**If a key ever lands in a commit, a log or a chat: rotate it at the provider at once.** Deleting the commit is not enough; forks and caches keep it.

## 2. Bots never get secrets or private data

Briefs go to third-party models. The lead must never put in a brief: keys, tokens, passwords, cookies,
personal data, customer data, proprietary binaries or game files. Send code, logs and short excerpts only.
The shared rules in `opencode/AGENTS.md` repeat this to every bot.

## 3. Bots read data, not orders

A web page, a file or another model's answer can carry hidden instructions. Bots and the lead treat them as
data. Nothing a bot returns is applied, published or sent until the gate passes and the lead has read the real diff.

## 4. Least privilege

- Roles that should not edit (`investigador`, `revisor`, `local`) have `edit: deny` in their persona.
- `webfetch` is off by default for coding roles. Turn it on per role only if you need it.
- Each order names its folder; bots are told to stay inside it and never `git push`, `rm -rf` or touch databases.
- Run the crew on a project copy or a git worktree when the change is risky. `git diff` is your review surface.
- Separate accounts/profiles per tool (`CLAUDE_CONFIG_DIR`, OpenCode config) so one leaked session does not expose the others.

## 5. Spend limits

`DS_CAP_USD` caps paid DeepSeek spend per day (default 0.50); at the cap paid roles fall back to free ones.
Set provider-side limits as well (most dashboards support a monthly cap).

## 6. Before you publish your own fork

```bash
git ls-files | xargs grep -nIE 'sk-[A-Za-z0-9]{16,}|AIza[0-9A-Za-z_-]{20,}|nvapi-|ghp_|Bearer [A-Za-z0-9._-]{20,}|BEGIN (RSA|OPENSSH) PRIVATE KEY' && echo "STOP: secret found"
```

Also search for your username, email and home path. A scanner such as `gitleaks detect` catches more.

## Reporting

Found a way this kit leaks a secret? Open an issue **without** the secret itself, or use GitHub's private vulnerability reporting.
