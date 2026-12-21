<p align="center"><img src="assets/banner.png" alt="coduo skills"></p>

# coduo-skills

The skills Coduo uses to build products with coding agents: 

```
sculpt an idea for a common understanding
        ↓
create standardized epics and tickets
        ↓
convert the plan into flow diagrams
        ↓
create a working prototype in your app's shell
        ↓
run your tickets unattended overnight
        ↓
park or resume any long running queue of tasks
        ↓
cleanup branches, worktrees and open tickets after a PR is merged
```


Also, product memory, prototypes, landing copy, pricing and SEO research.

This repo is a Claude Code plugin marketplace with two plugins:

| Plugin | What it is |
|---|---|
| `coduo` | The 32 skills below, hosted here |
| `mattpocock-skills` | Uses as base [Matt Pocock's engineering skills](https://github.com/mattpocock/skills), installed from upstream. `coduo-epic`, `coduo-tickets` and `coduo-implement` wrap his `to-spec`, `to-tickets` and `implement`, and the coduo-afk closeout review runs his `code-review`. Revondered to allow agents allow model invocation |

## Install

```bash
claude plugin marketplace add sahildave/coduo-skills
```
```bash
claude plugin install coduo@coduo-skills
```
```bash
claude plugin install mattpocock-skills@coduo-skills
```

To turn them on for one project only, commit this to the project's `.claude/settings.json` instead:

```json
{
  "extraKnownMarketplaces": {
    "coduo-skills": { "source": { "source": "github", "repo": "sahildave/coduo-skills" } }
  },
  "enabledPlugins": {
    "coduo@coduo-skills": true,
    "mattpocock-skills@coduo-skills": true
  }
}
```

## The workflow

| Step | Skill | Output |
|---|---|---|
| Think it through | `coduo-discuss` | `docs/product/<idea>/discussion.md` |
| Write the epic | `coduo-epic` | One GitHub issue with the spec and an `afk:` block |
| Cut the tickets | `coduo-tickets` | Child issues, a dependency DAG on the epic, the `tasks:` block |
| Run it unattended | `coduo-afk` | A branch, one verified commit per ticket, a PR |
| Park and resume | `coduo-afk-park` | A resume note on each epic's PR |
| Land it | `coduo-land-pr` | Merged PR, closed issues, no leftover branches or worktrees |
| Send a build to TestFlight | `coduo-testflight` | A cloud build from a pushed commit, processed in TestFlight with the repo's build number |
| Release a Mac app | `coduo-release-mac-app` | One shared script, run from any account through a 1-file config and a shim in the app, from a pushed commit to a signed, notarized, drafted build and a verified update feed, built on Depot or this Mac |
| Set up Mac app testing | `coduo-mac-test-setup` | An owner-run wizard for staging test accounts, the test sign-in and a probe that production stays off |

## All skills

**Building**

- `coduo-implement` — implement a spec or tickets with fidelity checks: experience criteria first, every stub finished or ticketed, verification shown, not described.
- `coduo-no-comments` — prune the comments a change adds, and turn the ones hiding a workaround or a policy into code. The last build step of `coduo-implement`. Or sweep a whole repo and install `scripts/no-comments`, a lint that fails on any new comment. Adapted from [pstack's no-comments](https://github.com/cursor/plugins/tree/main/pstack/skills/no-comments).
- `coduo-tasks` — write a `tasks/` folder for an overnight run with no tracker and no PRs (slash-only).
- `coduo-housekeeping` — close shipped-but-open tickets, file untracked work, and route what is left to an agent or a person.
- `coduo-secret-paste` — have the owner paste a secret into Infisical (and Depot CI) from a real terminal, so no agent ever sees the value.
- `coduo-testflight` — send a pushed commit to TestFlight in the cloud (Xcode Cloud's free hours first, Depot's macOS runner past them, one build number sequence), and give each app the standard TestFlight groups and encryption answer.
- `coduo-debate` — settle a plan or diagnosis by debating it with an independent sub-agent until you agree.
- `karpathy-guidelines` — baseline coding discipline: surgical changes, minimal solutions, stated assumptions, verifiable steps. Adapted from [forrestchang/andrej-karpathy-skills](https://github.com/forrestchang/andrej-karpathy-skills).
- `setup-coduo-toolchain` — install lint, format and type checks on the base branch so unattended lanes inherit them.
- `beautiful-dag` — draw a phased Mermaid dependency graph for a plan or an epic.

**Design and verification**

- `coduo-product-prototype` — build the frontend prototype an unattended run later wires a backend behind.
- `coduo-design-export` — export Paper artboards into the repo as the binding spec.
- `coduo-design-update` — treat a UI branch's design as final and bring tests, baselines and docs into line.
- `coduo-code-flow` — build an interactive architecture and flow map for a repo.
- `coduo-flow` — turn a session into linked topic notes and a rendered flow map.
- `coduo-install-on-phone` — build and install the app on real test phones, then say what to test.
- `coduo-mac-drag` — drive a real cross-app drag and drop on macOS to test a drop target.
- `coduo-mac-clean` — free disk space: pick which caches, build folders and AI models to delete, with Claude explaining the cost.

**Product and go-to-market**

- `coduo-product-market` — keep a repo's positioning signals, business rules and feature list.
- `coduo-pricing` — report the decided price, or price the competitors into a first range (slash-only).
- `coduo-landing-copy` — grade a landing page section by section and suggest copy.
- `coduo-seo-pain-point` — collect competitor complaints for pain-point SEO.
- `coduo-seo-ai-answers` — check how AI assistants answer a category's buyer questions.
- `coduo-jev` — design a TypeSafe Jev integration for one decision (slash-only).

## Contributing

These skills are edited in the maintainer's local skill store and copied here with
`scripts/sync-from-store.sh`, which refuses to publish a personal name or path. Open an issue for a
bug or a proposal. A pull request to a skill file is welcome, and the maintainer ports it to the store.

## License

MIT. `mattpocock-skills` is Matt Pocock's, under its own MIT license.

---

<p align="center">
  <a href="https://www.coduo.co">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/coduo-dark.svg">
      <img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/coduo-light.svg" height="56" alt="coduo">
    </picture>
  </a>
  <br>
  creating software<br>with intention
</p>

<p align="center">
  <a href="https://www.coduo.co"><img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/skilltopia.png" width="48" alt="skilltopia" title="skilltopia"></a>&nbsp;&nbsp;
  <a href="https://gitsu.app"><img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/gitsu.png" width="48" alt="gitsu" title="gitsu"></a>&nbsp;&nbsp;
  <a href="https://gitback.us"><img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/gitback.png" width="48" alt="gitback" title="gitback"></a>&nbsp;&nbsp;
  <a href="https://shareling.app"><img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/shareling.png" width="48" alt="shareling" title="shareling"></a>&nbsp;&nbsp;
  <a href="https://www.coduo.co"><img src="https://raw.githubusercontent.com/sahildave/coduo-skills/main/assets/apps/macappspace.png" width="48" alt="macapp.space" title="macapp.space"></a>
</p>
