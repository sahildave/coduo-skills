#!/usr/bin/env python3
import json
import pathlib
import subprocess
import sys

HOOK = pathlib.Path(__file__).with_name("block-secret-print.py")
FLAGS = "--env dev --path /web --projectId abc"

BLOCKED = [
    "cat .env*",
    "grep -rn KEY .env*",
    "(cd apps/web && cat .env)",
    "(cat .env)",
    "grep -A 2 KEY .env",
    'cat "apps/web/.env.local"',
    "cat .env",
    "cat apps/web/.env.local",
    "head -5 .env.production",
    "cd apps/web && tail -n 3 .env",
    "grep STRIPE .env.local",
    "grep -n '^DATABASE' apps/api/.env",
    "cat .env | grep STRIPE",
    f"echo $(infisical secrets get KEY {FLAGS} --plain)",
    f'echo "$(infisical export {FLAGS})"',
    f'echo "$(infisical secrets {FLAGS} -o json)"',
    f"echo `infisical secrets get KEY {FLAGS} --plain`",
    f'printf %s "$(infisical secrets get KEY {FLAGS} --plain)"',
    f'echo "after: $(infisical secrets get KEY {FLAGS} --plain)" 2>&1',
    f"infisical secrets {FLAGS}",
    f"infisical secrets {FLAGS} -o json",
    f"infisical secrets {FLAGS} --plain --silent | head -20",
    f"infisical secrets-manager secrets {FLAGS}",
    f"cd app && infisical secrets {FLAGS} --recursive",
    f"infisical export {FLAGS}",
    f"infisical export {FLAGS} --format json | jq .",
    f"infisical secrets-manager secrets export {FLAGS}",
    f"infisical secrets get STRIPE_KEY {FLAGS}",
    f"infisical secrets get STRIPE_KEY {FLAGS} --plain --silent 2>/dev/null",
    f"infisical secrets-manager secrets get STRIPE_KEY {FLAGS} -o json",
    f"infisical secrets set A=b {FLAGS} --show-values",
    f"infisical run {FLAGS} -- env",
    f"infisical run {FLAGS} -- env | grep STRIPE",
    f"infisical run {FLAGS} -- printenv STRIPE_KEY",
    f"infisical run {FLAGS} -- sh -c 'echo $STRIPE_KEY'",
    f"infisical run --silent {FLAGS} -- bash -c 'printf \"%s\" \"${{STRIPE_KEY}}\"'",
    "env",
    "printenv",
    "env | grep -i token",
    "cd /tmp && env | sort",
    "set",
    "ls\nprintenv\n",
    f"infisical --silent secrets {FLAGS}",
    f"infisical --domain https://x.io secrets {FLAGS}",
    f"infisical --silent run {FLAGS} -- env",
    f"infisical secrets --env dev get STRIPE_KEY --path /web",
    f"infisical run {FLAGS} \\\n  -- env",
    f"time infisical secrets {FLAGS}",
    f"npx infisical export {FLAGS}",
    f"/opt/homebrew/bin/infisical secrets {FLAGS}",
    f"infisical run {FLAGS} -- /usr/bin/env",
    f"infisical run {FLAGS} -- sh -c 'env'",
    f"infisical run {FLAGS} --command \"env\"",
    f"infisical run {FLAGS} -- sh -c 'echo $STRIPE_KEY >&2'",
    "env 2>&1",
    "time env",
    "if true; then env; fi",
]

ALLOWED = [
    "grep .env .gitignore",
    "grep -n '.env' .gitignore",
    "ls -la | grep .env",
    "git ls-files | grep .env",
    "rg '.env' src",
    'grep -rn ".env.local" src',
    "git status --short | grep -v '^?? .env.local'",
    "grep -c . .env.local 2>/dev/null",
    'cat "apps/web/.env.example"',
    "cat .env.example",
    "cat apps/web/.env.sample | head",
    "cut -d= -f1 .env",
    "cat .env | cut -d= -f1",
    "grep -q '^STRIPE_KEY=' .env && echo set",
    "grep -c KEY .env.local",
    "wc -l .env",
    "cat .envrc.md",
    "cat .env > .env.backup",
    "URL=$(grep '^DATABASE_URL=' .env | cut -d= -f2-)",
    "git commit -m 'never cat .env in a lane'",
    "ls -la .env .env.local",
    f'echo "len: $(infisical secrets get KEY {FLAGS} --plain | wc -c)"',
    f"""echo "$(infisical secrets {FLAGS} -o json | jq -r '.[].secretKey' | grep -c X)" """,
    f"""printf 'K=%s\\n' "$(infisical secrets get KEY {FLAGS} --plain)" > "$F" """,
    f'echo "$(infisical secrets get KEY {FLAGS} --plain)" | wc -c',
    f'X=$(infisical secrets get KEY {FLAGS} --plain); echo "${{#X}}"',
    f'echo "$(infisical run {FLAGS} -- npm test)"',
    "ls -la",
    "infisical secrets --help",
    "infisical secrets get --help",
    f"KEY=$(infisical secrets get STRIPE_KEY {FLAGS} --plain --silent)",
    f"curl -H \"Authorization: Bearer $(infisical secrets get TOKEN {FLAGS} --plain --silent)\" https://example.com",
    f"X=$(cd app && infisical secrets get TOKEN {FLAGS} --plain)",
    f"infisical secrets get STRIPE_KEY {FLAGS} --plain --silent | depot ci secrets set --from-stdin",
    f"infisical secrets get STRIPE_KEY {FLAGS} --plain | wc -c",
    f"infisical secrets get STRIPE_KEY {FLAGS} --plain > /tmp/key",
    f"infisical secrets set A=b {FLAGS}",
    f"infisical secrets delete A {FLAGS}",
    f"infisical secrets folders get {FLAGS}",
    f"infisical export {FLAGS} --output-file .env.local",
    f"infisical export {FLAGS} --format dotenv > .env.local",
    f"infisical run {FLAGS} -- npm run dev",
    f"infisical run {FLAGS} -- env NODE_ENV=test npm test",
    f"infisical run {FLAGS} -- sh -c 'echo \"$STRIPE_KEY\" | vercel env add STRIPE_KEY production'",
    f"infisical run {FLAGS} -- sh -c 'echo done'",
    "secret-names --env dev --path /web --project abc",
    "env | cut -d= -f1",
    "env | wc -l",
    "env NODE_ENV=test npm test",
    "printenv PATH",
    "set -euo pipefail; ls",
    "grep -rn 'infisical secrets get' docs/",
    "git commit -m \"docs: never run infisical export\"",
    "cat > notes.md <<'EOF'\ninfisical secrets --env dev\nenv\nEOF",
    "echo $HOME",
    f"infisical run {FLAGS} -- sh -c 'echo url=${{SITE_URL:+set}} len=${{#TOKEN}}'",
    f"I='--silent'; K=$( (cd app; infisical secrets get STRIPE_KEY {FLAGS} --plain $I); case \"$K\" in sk_test_*) ;; esac",
    "env | grep -c DATABASE_URL",
    "git commit -m \"docs: tests pass; infisical secrets get KEY is now refused\"",
    "git commit -m \"feat: hook\n\ninfisical export is refused unless -o\"",
    "gh pr create --title x --body \"Steps:\ninfisical secrets get KEY --plain\nenv\"",
    "infisical secrets --env dev set A=b",
    "infisical secrets --env dev delete A",
    "infisical secrets --env dev folders get",
    f"infisical --silent secrets get STRIPE_KEY {FLAGS} --plain | wc -c",
    "env | cut -d '=' -f1",
    "env | sort | cut -d= -f1",
    "grep -rniE \"^\\s*(set|begin|commit)\" src/",
    "grep -E '(env|printenv)' notes.md",
]


def verdict(command):
    result = subprocess.run(
        [sys.executable, str(HOOK)],
        input=json.dumps({"tool_name": "Bash", "tool_input": {"command": command}}),
        capture_output=True,
        text=True,
    )
    return result.returncode


failures = []
for expected, commands in ((2, BLOCKED), (0, ALLOWED)):
    for command in commands:
        actual = verdict(command)
        if actual != expected:
            failures.append(f"expected exit {expected}, got {actual}: {command!r}")

for failure in failures:
    print(failure)
print(f"{len(BLOCKED)} blocked cases, {len(ALLOWED)} allowed cases, {len(failures)} wrong")
sys.exit(1 if failures else 0)
