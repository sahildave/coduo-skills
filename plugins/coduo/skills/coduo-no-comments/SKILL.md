---
name: coduo-no-comments
description: "Remove code comments and keep what they knew: delete the ones that restate code or are stale, turn an excuse into a fix or an issue, and move a decision into the code or an ADR. Two modes: the comments a change adds (a build step of coduo-implement, on the task's own diff), or a sweep of a whole repo with a ratchet lint that stops new ones. Use for /coduo-no-comments, 'prune comments', 'ban comments', 'sweep the comments' or 'find useless comments in this repo'."
disable-model-invocation: false
---

A comment that restates the code costs reading and goes stale. A comment
that excuses a hack lets the hack spread. A comment that carries a fact means
the code, or a decision record, should carry it. Code ends with none.

## Verdicts

Every comment gets one:

| Verdict | It is | Action |
| --- | --- | --- |
| TAUTOLOGY | Restates names, a signature or the next line. Narration, dividers, template boilerplate, commented-out code. | Delete. |
| STALE | Names code, a file or a behaviour that is gone. Check with grep before you say so. | Delete. |
| EXCUSE | Admits a hack in our code: TODO, "for now", a swallowed error (an empty `catch`, or one holding only a comment), a magic sleep, a second copy, a suppressed lint that catches real bugs. | Fix it now if the fix is a few lines in files you already touch. Otherwise file an issue that says what done looks like. Then delete. |
| DECISION | A fact a reader of the code alone would lose: a platform, vendor or dependency limit, an owner ruling, the bug a line guards, an ordering or retention rule. | Say it in code first: a name, a named constant (`MERGED_TTL_MS`), a type, or a test that pins it. If code cannot carry it, move the comment's own words into `docs/adr/`. Then delete. |
| KEEP | A license or copyright header. A line a tool reads: `// ignore:`, a lint, format or coverage pragma, a shebang, a formatter's bare `//`. An existing doc comment on a public API that states its contract. | Keep, in both modes. A new one is not added (Mode 1). |

Unsure between TAUTOLOGY and DECISION: it is a DECISION. A workaround for
something we cannot change is a DECISION, not an EXCUSE. Never delete a
DECISION before its reshape or its record exists: the repo then says less
than before. Do not shorten a comment to save it.

## Mode 1: the comments your change adds

Scope: comment lines in `git diff <base>` plus new untracked files. Comments
on lines you only moved are out of scope.

1. Give each a verdict. In an AFK lane do it yourself. Interactive, on a
   large diff, a `reader` sub-agent on Sonnet may do it from
   `git diff <base> -U12` and this file, report only.
2. Act on each verdict as the table says.
3. Run the checks once, after the edits. Under `coduo-implement` that is its
   own Verify run.
4. Report the deletions, the reshapes, the issues filed and anything left.

Mode 1 runs on every change that adds a line: an AFK lane, a fix pass, a
review fix, a quick fix in a chat. None is too small to skip it.

If the repo has `scripts/no-comments`, it must pass. A new comment fails it.
Never raise `scripts/no-comments.baseline` or add a file to it (a renamed
file keeps its count), and never put a reason after a tool directive such as
`// ignore: <lint>`: the lint fails both. A new contract doc
comment is not added; the contract goes in a name, a type or a test.

## Mode 2: sweep a repo

Only when the user names the repo or a directory. Work in a worktree.

1. **Install the ratchet** if the repo has none. Copy `scripts/no-comments`
   from this skill into the repo's `scripts/`, run
   `scripts/no-comments --update` to write `scripts/no-comments.baseline`
   (comment lines allowed per file; a file not listed gets none), and call it
   from the repo's check (`scripts/check`, or a test that runs it). Add one
   line to AGENTS.md. `--update` only lowers the baseline; the check also
   fails when a file is under its count, until `--update` is run. The lint skips license
   headers (a leading block counts as one only when every sentence of three or
   more words in it is license text, so a note inside it is counted; an
   Xcode-template file header is a note) and tool directives, and counts JSX `{/* */}` and a trailing
   `/* */` after code; a kept contract doc comment stays in the baseline. A
   newer copy of the script can find comments the old one missed: prune them
   in the same change, since the baseline cannot go up.
2. **List every comment** with `scripts/no-comments --show <file>` and group
   consecutive lines into blocks with ids. Write batches of about 250 blocks.
3. **Classify** with one `reader` sub-agent on Sonnet per batch, in parallel.
   Each reads the batch and the code around it and writes
   `id, verdict, topic, text` (for a DECISION, the fact in one sentence).
4. **Recheck what they get wrong.** They judge from the comment's text and
   find almost no STALE or EXCUSE. Run two sweeps yourself: grep the comments
   for excuse words (TODO, FIXME, hack, workaround, for now, temporary), and
   look up every `[Symbol]` and file path a comment names. Hold back any
   TAUTOLOGY that gives a reason or names a platform (because, so, never,
   must, iOS, a `#123`): leave it under the ratchet for a later pass.
5. **Guard the deletions.** Skip lines inside a multi-line string or a
   heredoc. A bare trailing `//` is the Dart formatter's marker, not a
   comment. Before deleting, list every block whose only content is a
   comment (`catch`, `on X`, an empty `if`): deleting the comment leaves an
   empty block the analyzer flags. Never keep the comment as the fix: it is
   an EXCUSE. Reshape the block so the code says what happens (`continue`, a
   guard, a narrower exception type that acts, `Future.ignore()` on a call
   whose failure is meant to be dropped), and run the package tests, since a
   guard can miss a case the catch caught. Re-check each block's text against
   the file before deleting, since an earlier edit shifts line numbers.
6. **Write the records, then delete.** Group the DECISIONs that name a
   platform, a vendor, a bug or an owner ruling into a few records by subject,
   each entry headed by its file and the line of code it sat on, in the
   comment's own words. Fix any doc that pointed at a comment ("the snippet is
   on `foo`").
7. **Format, run the full check, lower the baseline**, and report the counts
   per verdict, the issues, the records and what the baseline still holds.

## Examples

- `// loop over the lanes` → TAUTOLOGY.
- `/// Values come from docs/design/system.md.` and the file is gone → STALE.
- `// TODO(settings): open the sheet once it is designed` on a key that does
  nothing → EXCUSE: an issue.
- `// merged PRs are cached 10 min; on error treat as not merged` → DECISION,
  in code: `MERGED_TTL_MS`, and a test for the error path.
- `// iOS ignores edge deferral while the home indicator is auto-hidden` →
  DECISION, in `docs/adr/`.

Adapted from pstack's `no-comments` and its Comment Sicko agent
(cursor/plugins, MIT, Lauren Tan): its fresh-eyes classifier whose report the
lead audits, and its rule that a constraint is encoded, not annotated. Added
here: the verdicts, issues for excuses, records for decisions and the
ratchet.
