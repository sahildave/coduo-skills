---
name: coduo-secret-paste
description: Store a secret the owner pastes into Infisical (and optionally Depot CI) without any agent seeing it. Use whenever the owner must paste an API key, token or password: "paste the key", "store this secret", a new provider token, a rotated credential.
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

Dev first, then prod. Run it with `--env dev`, check the feature works on dev, then run it
again with `--env prod`, only when the owner asks for prod. Never start with prod.

- Never run it through Bash or tell the owner to use Claude Code's `!` prompt. Neither has a
  terminal, so the paste is lost; the script refuses rather than storing an empty value.
- Never read, print or ask for the value in chat. Name the key and its path only.
- To check it landed, list key names (`infisical secrets ... -o json | jq -r '.[].secretKey'`),
  never values.
- To copy a secret already in Infisical somewhere else, pipe it
  (`infisical secrets get --plain --silent | depot ci secrets set --from-stdin`) and never print it.

## Tell the owner where the value is

- `--reason`: why the value is needed. Mark code with `backticks`.
- `--from <App>`: the app the value comes from.
- `--url`: the page the value lives on. Pass one whenever the value sits behind a
  dashboard; the owner opens it from the terminal and ticks off the steps one at a time.
- `--step`: one per click-path item, in order. Mark UI labels with *asterisks*.
