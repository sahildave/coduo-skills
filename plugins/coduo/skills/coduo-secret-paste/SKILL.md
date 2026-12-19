---
name: coduo-secret-paste
description: Store a secret the owner pastes into Infisical (and optionally Depot CI) without any agent seeing it. Use whenever the owner must paste an API key, token or password ("paste the key", "store this secret", a new or rotated credential), or to list which secret names an Infisical path holds without printing a value.
---

# Coduo secret paste

`scripts/secret-paste` (next to this file) reads one hidden paste from a real terminal,
stores it in Infisical, reads it back to confirm, and prints only its length.

## Run it

Start it with the terminal tool (`run_in_terminal`), then tell the owner to paste in that tab:

```bash
~/.agents/skills/coduo-secret-paste/scripts/secret-paste STRIPE_WEBHOOK_SECRET \
  --env dev --path /products/<name> --project <infisicalProjectId> \
  --from Stripe --reason 'The webhook in `src/billing/` checks each payment with it.' \
  --url https://dashboard.stripe.com/webhooks \
  --step 'Pick the `example.com` endpoint' --step 'Under *Signing secret*, click *Reveal* and copy it'
```

Add `--depot owner/repo [--workflow file.yml]` to set the same value as a Depot CI secret.

Dev first: run with `--env dev`, check the feature works on dev, and run `--env prod` only
when the owner asks for prod.

- Never run it through Bash or Claude Code's `!` prompt: neither has a terminal, so the
  script refuses.
- Never read, print or ask for the value in chat. Name the key and its path only.
- To check it landed, or to see which keys a path holds, run `scripts/secret-names`. It prints
  each name and the length of its value, never the value, and it is safe through Bash:

  ```bash
  "<this skill's base directory>/scripts/secret-names" --env dev --path /products/<name> \
    --project <infisicalProjectId> STRIPE_WEBHOOK_SECRET
  ```

  With key names it prints only those and exits 1 if one is missing. Never run a bare
  `infisical secrets` or `infisical export`: both print every value.
- To copy a secret already in Infisical somewhere else, pipe it
  (`infisical secrets get KEY --plain --silent | depot ci secrets set --from-stdin`) and never print it.

## The hook that refuses a printed secret

`hooks/block-secret-print.py` (PreToolUse on Bash) refuses commands that would print a
secret (bare `infisical secrets`/`export`, an uncaptured `secrets get`, `env`/`printenv`/`set`,
echoing an injected value, reading a `.env` file) and names what to run instead.

The `coduo` plugin registers it with `"onFailure": "block"`, so a crash refuses the call.
Without the plugin, add the same entry to `~/.claude/settings.json` under
`hooks.PreToolUse`, matcher `Bash`:

```json
{ "type": "command", "command": "python3 \"$HOME/.agents/skills/coduo-secret-paste/hooks/block-secret-print.py\"", "onFailure": "block" }
```

After changing a rule, run `python3 hooks/test-block-secret-print.py` from this skill's base directory; add the command shape
that prompted the change to its `BLOCKED` or `ALLOWED` list first.

## Tell the owner where the value is

- `--reason`: why the value is needed. Mark code with `backticks`.
- `--from <App>`: the app the value comes from.
- `--url`: the page the value lives on. Pass one whenever the value sits behind a
  dashboard; the owner opens it from the terminal and ticks off the steps one at a time.
- `--step`: one per click-path item, in order. Mark UI labels with *asterisks*.
