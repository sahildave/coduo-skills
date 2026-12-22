# Evidence for a PR

Pick the evidence class before you capture, keep it the same before and after
the fix, and name it in the report so the reviewer knows why other artifacts
are absent.

| Class | What to capture |
|---|---|
| `static-visual` | One failing-state screenshot and one fixed-state. Not one per navigation step. |
| `temporal` | A recording for an animation, gesture or crash sequence. Add a still only when the final frame matters. |
| `structural-runtime` | The exact log, assertion or red-first test. No media. |

A diff that changes what a route or screen renders is `static-visual` at
least: one capture on the base, one on the branch, for each changed route.
`structural-runtime` is for changes nothing draws.

## Where it goes

Evidence is published on the PR as an artifact named `evidence`, in the PR's
**Artifacts** tab. Never commit a screenshot, recording or HTML report as
evidence. Design baselines and test fixtures are product files, not evidence;
they stay in the repo.

Two cases:

- **Interactive:** capture outside the checkout, in
  `${TMPDIR:-/tmp}/evidence/<repo>-<task-or-issue>/`, numbered by step
  (`03-after-save-crash.png`). Publish once the PR is open.
- **AFK lane:** lanes do not publish. Save to `.agents/evidence/<task-or-issue>/`
  at the repository root (in a monorepo, never under an app's folder: the
  runner sweeps the root one only), name the files in your report, and stop.
  The runner commits them, sweeps them at close, and the Orchestrator publishes
  them (last section).

## Publish

`gh pr-artifact` is GitHub's own extension. If it is missing:
`gh extension install github/gh-pr-artifact`.

Write `report.md` next to the images:

```markdown
**Class:** static-visual. **Screens:** Settings.

| Before (`main`, `<sha>`) | After (this branch, `<sha>`) |
| :---: | :---: |
| ![Save button hidden](./01-before.png) | ![Save button visible](./02-after.png) |
```

After the last push:

```bash
gh pr-artifact publish <pr-url> --name evidence --body-file report.md \
  --attach 01-before.png --attach 02-after.png
gh pr-artifact list <pr-url> --json number,name,commitOid,url
```

Put the url in the PR body as `[Evidence](<url>)`. A bare link is shortened to
the PR number and loses the artifact.

- Use `![alt](./file.png)`. An `<img src="./file.png">` tag is not rewritten
  and shows a broken image.
- 50 attachments per command. Images up to 10 MB, videos up to 10 MB when the
  repo owner is on GitHub's free plan. More than that: one artifact per screen.
- An interactive report is one HTML file with its images as `data:` URIs:
  `gh pr-artifact publish <pr-url> report.html`. `--attach` is refused for HTML.
- On a public repo everyone can see the artifact. Keep private data out.

An artifact belongs to the commit it was published at, and a later push marks it
Outdated. If the new commits change what the evidence shows, capture and publish
again under the same name. If they do not, move it to the head:
`gh pr-artifact edit <pr-url> evidence --commit <head-sha>`.

## Publish an AFK epic's evidence

The close sweep has removed the files from the branch, so read them from the
commit before it. On the run branch, with `<base>` as the PR's base:

```bash
dir=$(mktemp -d)
sweep=$(git log -1 --first-parent --diff-filter=D --format=%H origin/<base>..HEAD -- .agents/evidence)
src=${sweep:+$sweep^}; src=${src:-HEAD}
git diff -z --name-only --diff-filter=AM "origin/<base>...$src" -- .agents/evidence |
  xargs -0 -r git archive "$src" -- | tar -x -C "$dir"
```

`$dir` empty means the epic captured nothing: publish nothing and say so.
Otherwise publish one artifact per task, named `evidence <task>`, and link each
in the resolution comment. Attach the images; put text files (`summary.md`, the
failing lines of a log or JSON) in the report itself.
