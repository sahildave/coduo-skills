---
name: setup-coduo-toolchain
description: Provision a repo's lint / format / type toolchain on the base branch, keyed on the platform, idempotently and confirm-before-write, plus an empty lessons home. Use for "set up the toolchain", "wire up eslint/typescript here", "add linting/formatting to this repo", as the follow-up to setup-coduo-agents, or before an AFK run so lanes inherit deps they cannot install.
disable-model-invocation: false
---

# Provision a project's toolchain

The Layer 2 companion to `setup-coduo-agents`: that skill wires agent context
(plugins, AFK roles); this one changes the repo so every session and lane starts
from the same enforced baseline.

**Precondition:** `.claude/settings.json` has the `extraKnownMarketplaces` entry
for `coduo-agents`. If absent, say so and offer to run `setup-coduo-agents`
first, because this skill installs the commands the repo's `defaultChecks` will
name. Flutter (no marketplace plugin) skips this.

Two invariants:

- **Install on the base branch, never in a lane.** AFK protects `package.json`,
  so a lane's dependency edit is reverted and its green invalidated; the epic
  then dies at the first lane needing the package, with an error that never
  names it. On a bun repo commit `bun.lock` too (it is not protected).
- **Idempotent.** Detect what is wired and skip it. Never append a second config
  block or reinstall a present dependency.

## Steps

1. **Detect the platform** from `package.json`, the lockfile and top-level
   configs: React web (Next.js / Vite), React Native / Expo, SwiftUI / native
   Apple, Tauri, Flutter (`pubspec.yaml`), other. The lockfile fixes the package
   manager for every install (`bun.lock`/`bun.lockb` bun, `pnpm-lock.yaml` pnpm,
   `package-lock.json` npm, `yarn.lock` yarn).
2. **Diff against wired.** For the platform's row below, mark each dep and each
   config (present and carrying the intended rule) present or missing. If the
   missing list is empty, note "toolchain already provisioned" and go to step 7.
3. **Confirm before writing.** One message: platform, the exact install command,
   the exact files to create or edit, the base branch. Ask whether to proceed and
   whether any package is deliberately absent. Wait for the answer.
4. **Install** the missing deps as dev dependencies from the repo root with the
   detected package manager.
5. **Write config, merging.** Extend what the framework ships (`eslint-config-next`
   or the flat preset) and add only the plugins below; set `"strict": true` in
   place in `tsconfig.json`. Edit an existing config rather than replacing it;
   never emit a second `eslint.config.*`. Write the lessons home (below).
6. **Verify.** Run lint, typecheck and format:check (or the platform equivalent)
   once. Re-run step 2: an empty missing list is the idempotency proof; record
   it. Run the lesson probe. Do not commit; repo owners commit their own changes.
7. **Check the merge gate.** The repo's full check must run before every merge:
   in a PR workflow, or as a commit status listed under `mergeChecks` in the
   default branch's `.afk-setup/config.yaml`. PR workflows skip drafts and also
   trigger on `ready_for_review`; expensive Mac checks run once, by command, after
   review. If the gate is missing, tell the user and offer to add it. In a
   Coduo repo, follow "Which gate a repo gets" in coduo-expo-factory's
   `docs/adopt/merge-gates.md`.
8. **Report** platform, deps installed, files written, verify result, the merge
   gate (present, or missing and offered), and: for an AFK run, these deps and the lockfile must be committed on the base branch
   before the epic starts. Any check line added to `.afk-setup/config.yaml`
   still needs a tier (per-lane versus post-merge, by the host singleton the
   command touches); send the user to `coduo-afk` for that.

## Dispatch table

The single source of truth for what each platform installs.

| Platform | Install (dev deps) | Config |
|---|---|---|
| React web (Next.js / Vite) | `eslint-plugin-react`, `eslint-plugin-react-you-might-not-need-an-effect`, `@eslint-community/eslint-plugin-eslint-comments`, `prettier` + `prettier-plugin-tailwindcss` (exact versions), `@shadcn/lint` (Tailwind v4 only); `cn` as a runtime dep replacing `clsx` + `tailwind-merge` (Tailwind v4 only) | `eslint.config.mjs`: framework preset + the two react plugins (`react-you-might-not-need-an-effect` at `recommended`) + `complexity` + the `@/` import rule + `@shadcn/lint` registered + ESLint lessons home; `.prettierrc.json` + `.prettierignore` and one format commit; `format`, `format:check`, `typecheck` scripts, each a check line; `.vscode/settings.json` + `extensions.json`; `tsconfig.json` strict; `src/lib/utils.ts` re-exporting `cn` |
| React Native / Expo | the two react plugins + `@eslint-community/eslint-plugin-eslint-comments`; `@shadcn/lint` only with NativeWind | flat `eslint.config.mjs` (no Next preset) + `complexity` + `@shadcn/lint` registered (NativeWind only) + ESLint lessons home; `tsconfig.json` strict |
| SwiftUI / native Apple | SwiftLint via the SwiftLintPlugins SPM dependency, run through its command plugin as a check line (`swift package plugin --allow-writing-to-package-directory swiftlint lint Sources App`); `pointfreeco/swift-snapshot-testing` (`from: "1.18.0"`, product `SnapshotTesting` on the test target); `brew install swiftlint swiftformat` only as local convenience; host-level once per machine: `brew install ast-grep`, and when the repo ships `scripts/design/` board renderers (mac recipe ≥ 1.9.0) `python3 -m pip install --user --break-system-packages playwright && python3 -m playwright install chromium` | `.swiftlint.yml` at repo root; the lint line in `.afk-setup/config.yaml` check lists; one committed snapshot test with its `__Snapshots__/` reference; ast-grep lessons home |
| Tauri | React-web eslint deps for the webview; `@shadcn/lint` if Tailwind v4; `@ast-grep/cli` | webview: `eslint.config.mjs` + `complexity` + `@shadcn/lint` registered + ESLint lessons home; `src-tauri`: `rustfmt.toml` + `cargo clippy` + ast-grep lessons home |
| Flutter / Flutter games | none (`flutter_lints` ships with `flutter create`) | every package's `analysis_options.yaml`: `analyzer.language` `strict-casts`, `strict-inference`, `strict-raw-types` true; one `scripts/check` (pub get, analyze, test per changed package; `--all` for every package) as the only check line; AFK lists per the Flutter note |
| other | none | ask what the project lints with before writing anything |

### Web and React Native notes

- **`react-doctor`** is a plugin wired by `setup-coduo-agents`, not an npm dep;
  its diff-scoped CI gate, if wanted, is a separate CI step.
- **`eslint-plugin-react`** is needed on Next too: Next does not bundle the full
  `plugin:react` ruleset.
- **`@shadcn/lint`: register, never configure.** Add `plugins: { shadcn }` and
  stop: no `shadcn/no-restyle` or other rule, no component-override block. What
  a design system allows is the repo owner's later decision. Needs ESLint ≥ 9.30
  and Node ≥ 20.19 (on Oxlint ≥ 1.80, `jsPlugins` in `.oxlintrc.json`, same
  zero-rules rule). Skip it on a repo with no Tailwind.
- **`complexity`** is ESLint core: `rules: { complexity: ["warn", { max: 20 }] }`
  in the same config object as the plugins. Keep an existing threshold.
- **Prettier, matched to the code there.** Install both packages with `-E`. Set
  only what differs from Prettier's defaults in the repo's majority style
  (Coduo web repos are usually `{"semi": false, "printWidth": 100}`), plus
  `"plugins": ["prettier-plugin-tailwindcss"]`, `"tailwindStylesheet"` pointing
  at the CSS file with `@import "tailwindcss"`, and `"tailwindFunctions": ["cn",
  "cva"]`. `.prettierignore`: the lockfile, `vendor/`, `public/`, `*.md` and
  markdown content, and every generated or synced file (grep for `do not edit`,
  `Generated by`, `synced from`), because a test comparing generated output to a
  fresh build fails once Prettier touches it. Run `<pm> run format` as its own
  commit with no hand edits and add that sha to `.git-blame-ignore-revs`. No
  `eslint-config-prettier`: nothing here carries formatting rules.
- **One import form inside `src/`: the `@/` alias.** `no-restricted-imports`
  over `src/**` with pattern `{ regex: "^\\.\\./(?!.*\\.mjs$)", message: "Import
  from inside src/ through the @/ alias, not ../." }`. The `.mjs` exception lets
  tests reach scripts outside `src/`. ESLint replaces a rule's options between
  config objects, so merge the pattern into any existing `no-restricted-imports`
  block and repeat it for each folder that block `ignores`. Rewrite existing
  `../` imports to `@/` first (a short node script), then turn the rule on.
- **VS Code format and fix on save.** Merge into `.vscode/settings.json`:
  `"prettier.requireConfig": true`; a
  `"[javascript][javascriptreact][typescript][typescriptreact][json][jsonc][css]"`
  block with `editor.defaultFormatter: esbenp.prettier-vscode`,
  `editor.formatOnSave: true`, `editor.codeActionsOnSave: { "source.fixAll.eslint":
  "explicit" }`; `"eslint.workingDirectories": [{ "mode": "auto" }]`; and
  `"typescript.preferences.importModuleSpecifier": "non-relative"` (and the
  `javascript.` twin), because the default `shortest` writes `../` imports that
  break the `@/` rule. `.vscode/extensions.json` recommends
  `esbenp.prettier-vscode` and `dbaeumer.vscode-eslint`. Leave
  `prettier.ignorePath` alone (v12 finds a subfolder's `.prettierignore`).
- **`typecheck` is `next typegen && tsc --noEmit`** on Next (plain `tsc --noEmit`
  on Vite); without `typegen` a fresh worktree reports `RouteContext` and
  `LayoutProps` missing. `typegen` loads `next.config.ts`, so the check line takes
  the build line's inline env values. Add `format:check` and `typecheck` to the
  check lists beside `lint`.
- **`cn`** ([shadcn-ui/cn](https://github.com/shadcn-ui/cn)) on Tailwind v4:
  install `-E` (0.x), remove `clsx` and `tailwind-merge` if nothing else in
  `src/` imports them, keep `src/lib/utils.ts` as `export { cn } from "cn"`
  (`shadcn add` imports from `@/lib/utils`). On Tailwind v3 keep
  `tailwind-merge` v2.
- Prefer the framework's own lint command (`expo lint`) over inventing one.

### Apple notes

- **SwiftLint: the build-tool plugin form is a trap** (SwiftLintPlugins 0.65.1 /
  Swift 6.2): attached to targets it compiles and reports nothing. Use the
  command plugin, which also covers `App/`, and prove it with a deliberate
  violation (e.g. `force_unwrapping`) before reporting done.
- **Snapshot testing is toolchain**, the only gate that sees a screen. Snapshot
  `NSHostingView(rootView:)` with a frame set: the SwiftUI `.image` strategy is
  iOS/tvOS only, and a zero-sized hosting view traps (`Fatal error: View not
  renderable`). First run records and fails, second passes; commit the
  reference. Package views run under `swift test`; `App/` views need the host-app
  test target run by `xcodebuild … test` (factory recipes ≥ 1.6.0 ship it; older
  repos copy the `bundle.unit-test` target from a factory `project.yml`, with
  explicit `TEST_HOST`, `BUNDLE_LOADER` and `PRODUCT_MODULE_NAME`, because a
  `PRODUCT_NAME` with a space breaks the derived values). Run `xcodegen generate`
  after adding or renaming a test file.
- **Prefire turns every `#Preview` into a snapshot test.** Pin the package to
  `main` revision `a895478bf5a4e9dfe6bad9c1b6e1bf30d6c2602d` (the 5.7.1 tag
  does not build for macOS). The xcodebuild gate needs
  `-skipPackagePluginValidation`; never commit a `PreviewTests.generated/`
  folder. Before recording, give every `#Preview` that touches a live
  singleton, on-disk store or clock a deterministic stand-in, because the
  recording is a committed baseline (a baked-in trial countdown went red twenty
  minutes later). Expect that pass to surface real defects in branches the live
  preview never reached.
- **Board-versus-build comparison runs on Opus.** `claude -p` reads a local PNG
  named in the prompt, so an element inventory can be a `checks:` entry. Measured
  on five board/build pairs, six decisive findings, the closed icon set supplied:

  | Model | Found | Tokens | Time |
  |---|---|---|---|
  | Haiku 4.5 | 2/6 | 45,423 | 34s |
  | Sonnet 5 | 4/6 | 70,030 | 70s |
  | Opus 5 | 6/6 | 61,701 | 54s |

  Haiku was inconsistent on the same image. Every coduo skill that compares a
  screen against a board points here for the model.
- **Vision pass dependencies.** The shell gates (`vision-judge.sh`,
  `vision-pass.sh`, `vision-pass-all.sh`) need only `claude`, `jq`, `sips`. The
  Python board renderers (`render-boards.py`, `board-regions.py`,
  `board-spec.py`, `render-mutants.py`) need Playwright with Chromium and network
  at render time (Google Fonts). That is a host install lanes inherit, so do it
  before the first design wave, or the first design task dies on a
  ModuleNotFoundError. On Homebrew Python use `--user --break-system-packages`
  (PEP 668); a `brew upgrade` that bumps the Python minor empties the user site,
  so re-check after. Verify with a real launch: `from playwright.sync_api import
  sync_playwright` then one `chromium.launch()`.

### Flutter note

`defaultChecks` and `integrationChecks` are `scripts/check`; `baselineChecks` is
`scripts/check --all` (plain finds nothing changed on a fresh branch). No iOS or
Android build in any check: the phone install is the human gate. Leave
`worktreeSetup` empty (the script runs `pub get`; the pub cache is shared). Put
`gates: [scripts/check, "flutter analyze", "flutter test", "flutter pub"]` on
implementer, verifier and fixer, because Flutter writes to its SDK cache and
`~/.pub-cache` outside the sandbox. Ignore `.afk/`. AFK does not protect
`pubspec.yaml` or `pubspec.lock`, so order tickets so two parallel lanes do not
both change the lock. Baseline tests: a test's name starts with a feature-map ID
or names the bug or data rule it guards, plus one golden per app; put that in
root `AGENTS.md` and on one line in `roles.implementer.notes` (the config parser
rejects multi-line scalars), since `coduo-implement` is test-first by default.
Before deleting a test, break the line it covered and see another test fail.
Skip the `flutter/games` templates, formatter gates and custom lint packages
until a product needs one. No lessons home yet: ast-grep parses Dart but bare
call patterns do not match, so a first lesson uses a `kind` or `regex` rule.

## Lessons home

A lesson is how a fixed review finding stays fixed: a lint rule written
test-first (red fixture = pre-fix code, must report; green = fixed code, must
stay silent) or a standards line. Closeout writes lessons (afk-claude#152); this
skill gives each repo an empty, already-gated home. Worked example: harbour
`eslint.lessons.mjs` and `docs/agents/lesson-rules-audit.md`.

**ESLint** (React web, React Native, Tauri front end):

- Copy `templates/eslint.lessons.mjs` to the repo root: a local `lessons` plugin,
  one rule per lesson built by `lesson(selector, message)` (not
  `no-restricted-syntax` entries, which overwrite each other across config
  objects).
- In `eslint.config.mjs`: `import { lessons } from "./eslint.lessons.mjs";` and
  spread `...lessons` into the exported array.
- Copy `templates/eslint.lessons.test.mjs` into the unit suite and fix the import
  path. It fails when a rule lacks an `invalid` or a `valid` case. It is vitest;
  on jest drop the `vitest` import and the three `RuleTester.*` lines.
- Described suppressions: spread `comments.recommended` from
  `@eslint-community/eslint-plugin-eslint-comments/configs` and set
  `"@eslint-community/eslint-comments/require-description": "error"`, so every
  `eslint-disable` carries `-- <why>` (ESLint core cannot require one).
- The existing lint and unit-test check lines already run the lessons.

**ast-grep** (SwiftUI / native Apple, Tauri `src-tauri`):

- **Swift: the factory is the source.** A repo generated from
  coduo-swiftui-factory already carries this home (`sgconfig.yml`, `.ast-grep/`,
  the check lines); verify and skip. Other Swift repos copy those files and check
  lines from the factory's `recipes/<recipe>/template/` (coduo-swiftui-factory#45).
- Install: Swift, `brew install ast-grep` (no `package.json`; lanes inherit the
  host `PATH`, so confirm `ast-grep --version`). Tauri, `@ast-grep/cli` as a dev
  dep. Call the binary `ast-grep`; `sg` is a system command on Linux.
- `sgconfig.yml` at the root, with `.ast-grep/rules/` and `.ast-grep/test/`
  empty (a `.gitkeep` in each):
  ```yaml
  ruleDirs:
    - .ast-grep/rules
  testConfigs:
    - testDir: .ast-grep/test
  ```
- Add to `defaultChecks` in `.afk-setup/config.yaml` (prefix `<pm> exec` on
  Tauri). `ast-grep test` passes a rule with no test file, so the third line is
  the fixture gate:
  ```yaml
  - ast-grep scan --error
  - ast-grep test --skip-snapshot-tests
  - 'for r in .ast-grep/rules/*.yml; do [ -e "$r" ] || continue; id=$(sed -n "s/^id: *//p" "$r"); grep -lqs "^id: *$id$" .ast-grep/test/*.yml || { echo "lesson $id has no fixtures in .ast-grep/test/"; exit 1; }; done'
  ```
- SwiftLint `custom_rules` holds token bans only; structural lessons live here.

**Lesson probe** (step 6, once per lessons home):

1. Add a throwaway lesson with red and green fixtures. ESLint: selector
   `CallExpression[callee.name='eval']`, red `eval(x)`, green `evaluate(x)`.
   ast-grep Swift: `pattern: try! $E`, red `let a = try! load()`, green
   `let a = try load()`.
2. Run the suite (`<pm> exec vitest run <test file>` / `ast-grep test
   --skip-snapshot-tests`): it passes.
3. Loosen the rule to match everything (`CallExpression`; `kind:
   call_expression`): it fails on the green fixture. Record both outputs.
4. Remove the sample and fixtures and re-run: it passes on the empty home.

Re-run this skill whenever a repo gains a platform whose toolchain it lacks.
