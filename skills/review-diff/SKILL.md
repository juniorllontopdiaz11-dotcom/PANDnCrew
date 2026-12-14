---
name: review-diff
description: Review another agent's diff for real defects before it is accepted. Use for the reviewer role, before calling any bot work done, and when a gate passed but behavior looks wrong.
---

# Review a diff

You did not write this change. Your job is to find what breaks, not to restyle it.

1. Read the brief first: goal, files, limits. Anything outside them is a finding.
2. Read the real diff (`git diff` or `diff -u file.pre-<TAG> file`), not the bot's summary.
3. For each hunk ask:
   - Does it do what the goal says, for every input, including empty, zero, max, error paths?
   - Does the knob default keep the old behavior exactly?
   - Any leftover debug print, hardcoded path, secret, commented-out block?
   - Line endings and encoding unchanged?
4. Run the gate yourself. Then run one check the gate does not cover.

## Report (max 10 lines)
```
VERDICT: ACCEPT | FIX | REJECT
path:line: severity: problem. fix.
GATE: <cmd> rc=<n>
NOT CHECKED: <list>
```
No praise, no style nits unless they change meaning.
