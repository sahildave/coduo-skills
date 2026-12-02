#!/bin/sh
# PreToolUse(Bash): refuse an agent's own cache cleanup; caches, models and DerivedData go through coduo-mac-clean.
# Blocks a delete (rm, rmdir, unlink, trash, find -delete) whose command text names a root mac-clean owns,
# the cache-clean commands mac-clean runs itself, and mac-clean -y. One exception: a plain rm of literal
# DerivedData/<folder> paths, the coduo-land-pr teardown. Greps the whole text, so a root held in a
# variable or reached by cd is still seen. printf, not echo: macOS sh's echo expands backslashes.
cmd=$(jq -r '.tool_input.command // ""' | tr '\n' ';' | tr -d '"'"'")

H='(~|\$HOME|\$\{HOME\}|/Users/[^/[:space:]]+)/'
END='(/|[[:space:];*]|$)'
ROOT="${H}(Library/Developer/Xcode/DerivedData|Library/Caches(/(org\.swift\.swiftpm|CocoaPods)|/?\*?([[:space:]]|;|$))|\.npm${END}|\.cache/(uv|huggingface)|\.bun/install/cache|Library/pnpm|ComfyUI[^/[:space:]]*/[^[:space:]]*models|\.ollama${END}|\.lmstudio${END})"
DEL='(^|[;&|(`/[:space:]])(rm|rmdir|unlink|trash)[[:space:]]|[[:space:]]-delete([[:space:];]|$)'
LITERAL_DD="^[[:space:]]*rm[[:space:]]+(-[rRf]+[[:space:]]+)*(${H}Library/Developer/Xcode/DerivedData/[A-Za-z0-9._-]+/?[[:space:]]*)+(2>/dev/null)?[[:space:];]*$"
CLEAN='(npm[[:space:]]+cache[[:space:]]+clean|pnpm[[:space:]]+store[[:space:]]+prune|uv[[:space:]]+cache[[:space:]]+(clean|prune)|brew[[:space:]]+cleanup|pod[[:space:]]+cache[[:space:]]+clean|simctl[[:space:]]+(delete[[:space:]]+(all|unavailable)|erase[[:space:]]+all)|ollama[[:space:]]+rm|huggingface-cli[[:space:]]+delete-cache|hf[[:space:]]+cache[[:space:]]+(delete|rm|prune)|mac-clean[^;&|]*[[:space:]](-y|--yes)([[:space:];]|$))'

block() {
  cat >&2 <<'EOF'
Blocked by the stray-cleanup hook: agents do not clean caches, models or DerivedData by hand.
- If the owner asked to free space: use the coduo-mac-clean skill. Run its mac-clean script with --dry-run --no-claude, show the table, and let the owner run mac-clean in their own terminal.
- If you only need DerivedData folders gone: run one rm -rf naming each folder by its full literal path (no variables, no globs, nothing else in the command).
- If this is only text (a commit message, a doc), put it in a file first.
Otherwise skip this step.
EOF
  exit 2
}

printf '%s\n' "$cmd" | grep -Eq "$CLEAN" && block
if printf '%s\n' "$cmd" | grep -Eq "$DEL" && printf '%s\n' "$cmd" | grep -Eq "$ROOT"; then
  printf '%s\n' "$cmd" | grep -Eq "$LITERAL_DD" && exit 0
  block
fi
exit 0
