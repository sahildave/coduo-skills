---
name: coduo-landing-copy
description: "Landing-page copy for a Coduo product: grade each section against features.md, show 2-3 copy variants per picked section on the real route behind a switcher, then fold the pick in. Use when reviewing, rewriting or filling in landing or homepage copy, the hero, section text or calls to action. A new layout or redesign is `coduo-product-prototype`."
disable-model-invocation: false
---

# Landing copy

The page stays; the words change. Work in the landing page's own components and
styling.

- **Maturity**: how finished a section's copy is: `placeholder`, `draft` or
  `polished`. It decides how hard you touch the section.
- **Variant**: one candidate version of a section's copy, rendered on the real page.
- **Fold**: putting the picked variant into the real component and deleting the rest.

## Voice

The house voice is `unslop`: plain, dry, no hype. A preset the user names
("technical", "warm", "playful") sets the tone; these rules still bind every line:

1. Hero and section sentences stay at 20 words or fewer.
2. Concrete verbs and nouns instead of "innovative", "seamless", "world-class",
   "supercharge", "unlock".
3. Claim only what ships today; features.md's Evidence column is the test.
4. **Swap test.** A line that would work unchanged on a competitor's site gets
   rewritten until it names something only this product does or says.
5. A section that reads like a SaaS landing page gets rewritten drier.
6. Each section passes the **5-second test** on its own job: a visitor can say
   what it is, what is in it for them, and what to do next. The hero passes all
   three.

The repo's own voice doc wins where it is stricter.

## Steps

### 1. Read the inputs

1. The root `AGENTS.md` and `CLAUDE.md` and any in the landing folder. Note
   i18n (strings in locale files?), screenshot or e2e baselines covering the
   landing page, and anything that owns the landing folder.
2. `docs/product/features.md`, written by `coduo-product-market` (its SKILL.md
   defines the format). Read the tiers (Must-have, Good-to-have, Extra), the
   **Baseline alternative** and **Named competitors** header lines, and two
   sections: a `## Positioning flags` promise is parity, so it never leads the
   hero as the reason to switch; a `## Claims the code contradicts` line is copy
   to rewrite. If features.md is missing, stop, tell the user to run
   `coduo-product-market` in audit mode first, and offer to run it.
3. `docs/product/product-market.md` if present: PM-NNN signals and their
   "Landing-page use" fields.
4. The repo's design or voice doc: a `.claude/skills/*-design/` skill (its copy
   or voice section), `docs/design/`, or a `DESIGN.md`.
5. The landing source, the file that serves `/` on the marketing site. List
   candidates from tracked files, so build output and agent worktrees stay out:

   ```bash
   git ls-files | grep -E '(^|/)(app/(\([^/]*\)/)?page\.[jt]sx?|pages/index\.[jt]sx?|index\.astro|routes/\+page\.svelte|index\.html)$' \
     | grep -vE '^(docs|\.claude|e2e|tests?)/'
   ```

   A product app's shell (a bare Vite `index.html` mounting a root div) is not
   the landing page; the marketing route usually sits in `landing/`, `web/`,
   `site/` or a route group like `app/(landing)/`. If two candidates remain, ask.
   Read the page file, every section component in render order, and any data or
   content file they take strings from. Note the tests that assert on copy
   strings: the fold updates them.
6. Decisions already made: a landing folder under `docs/product/` and open
   landing-copy tickets. A recorded decision is input, not something to
   re-propose.

**Done when** you can name the route file, every section component in render
order, the baseline alternative, the Must-have features, the voice doc (or
"none"), and the repo rules touching landing copy.

### 2. Grade maturity, then report

Grade each section (hero, feature blocks, social proof, pricing teaser, FAQ,
final call to action, footer):

| Maturity | Signs | What you do |
| --- | --- | --- |
| `placeholder` | lorem ipsum, TODO, template copy ("Build faster", "Your all-in-one platform"), a feature that does not exist, sample names | Write new copy from features.md |
| `draft` | real and about this product, but vague, long, boasting, fails the swap test, or buries the benefit | Full review with the `copy-editing` skill's sweeps |
| `polished` | specific, passes the voice rules and the 5-second test | Minimal edits; say "leave it" when nothing is wrong |

Then map features.md onto the page. A Must-have the page never mentions is a
finding and goes first; a section featuring an Extra while a Must-have is
missing is the second.

Write the report before changing anything:

```markdown
## Landing copy: <product>, <date>
Route: <file>. Baseline alternative: <from features.md>. Voice: <preset>.

### Missing Must-have features
- <feature>: not on the page. Belongs in <section>. Evidence: <features.md Evidence>.

### Sections
| # | Section (component) | Maturity | Why (quote the line) | Proposed action |

### Quick wins / High impact
- Quick win: <one-line edits on draft and polished sections>
- High impact: <hero clarity first, then missing Must-haves, then placeholder sections>
```

A hero that fails the 5-second test goes first under High impact.

**Done when** every section has a row with a quoted line, and every Must-have is
matched to a section or listed as missing. Ask which sections to work on before
step 3.

### 3. Build variants on the real page

For each picked section, write 2 or 3 variants that differ in angle (lead with
the baseline pain, with the Must-have feature, or with the outcome), not in
wording. A picked `polished` section keeps its current copy as one variant.

Render them with the `prototype` skill's UI branch, sub-shape A: the existing
route plus the `?variant=` search param. That skill calls copy-only variants an
anti-pattern; here they are the point, so variants change copy only and leave
components, styles and layout untouched.

The switcher is a **DialKit** panel (npm `dialkit`, github.com/joshpuckett/dialkit),
not that skill's `PrototypeSwitcher`: one select per picked section. The URL is
the state: the panel reads its defaults from `?variant=` and writes each pick
back, so a link reproduces the selection.

- Read DialKit's README and `node_modules/dialkit/dist/*.d.ts` first and use the
  calls they declare. Working reference, in harbour:
  `src/components/dev-persona-bar/dev-persona-bar-view.tsx` (`DialRoot`,
  `useDialKitController`; DialKit exposes values, not a change event, so write
  the URL on the difference) and `dev-persona-bar.tsx`, which loads the view
  through `next/dynamic`. Load the panel the same way, so no route bundles it
  statically.
- Import a local `dialkit.css`: the package's `dist/styles.css` with its Google
  Fonts `@import` removed. Never import the package's own CSS.
- Render the panel only when `process.env.NODE_ENV !== 'production'`.
- If the landing package lacks `dialkit`, `npm install -D dialkit` there (dev
  dependency only) and say so; the fold uninstalls it.

Three rules make the fold check reliable:

- `variant` is the only search param you add. Its value names section and
  variant: `?variant=hero-A`; a mix is `?variant=hero-A,features-C`. Never a
  second key such as `?hero=`.
- Every variant component's name starts with `CopyVariant` (`CopyVariantHeroA`).
- Every branch that reads `variant`, every variant string constant, and every
  file you add (panel and `dialkit.css` included) carries the comment marker
  `landing-copy-variant`, on the same line or the line above.

With locale files, keep variant strings next to the component as marked
constants; locale files get only the winner, at the fold.

Run the landing dev server (`.claude/launch.json` or the `package.json`
script) and open each variant once.

**Done when** every variant URL loads and the user has the URLs, one line per
variant naming its angle.

### 4. Pick

The user picks per section or asks for another round. A new round replaces the
losers; keep at most 3 alive.

### 5. Fold

Only this step catches a leftover switcher (some repos keep the landing folder
out of their screenshot gate), so fold before any commit:

1. Write the winning copy into the real components (and locale files), with no
   variant condition. Update tests that asserted on the old strings.
2. Delete the DialKit panel and `dialkit.css`, every losing variant and its
   constants, every `CopyVariant*` component and every file you added. If step 3
   installed `dialkit`, uninstall it in the landing package.
3. Run the fold check from the repo root. The first grep covers the whole repo
   (the panel can sit outside the landing folder) and names DialKit's symbols,
   never the package name, so a lockfile cannot match. The second stays inside
   `<landing>`, because docs mention `variant` in prose:

   ```bash
   landing='<landing>'   # quoted: route groups such as src/app/(landing) have brackets
   git grep -nE --untracked \
     'landing-copy-variant|CopyVariant|DialRoot|useDialKitController|dialkit\.css' ; \
     echo "repo-check exit=$?"
   grep -rnE --exclude-dir=node_modules --exclude-dir=.next --exclude-dir=dist \
     '[?&]variant=|get\(.variant.\)|searchParams\??\.variant\b' "$landing" ; \
     echo "landing-check exit=$?"; git status --short
   ```

   Both greps print nothing and both exits are `1`; show the output verbatim. A
   match is a leftover: remove it and rerun. Exception: a DialKit panel that was
   in the repo before step 3 stays, named to the user. Every new file in
   `git status` must be one the user meant to keep.
4. Run the repo's landing checks from step 1 (lint, typecheck, and screenshot or
   e2e tests covering the page). Re-baseline an intended screenshot change in
   the same commit.

**Done when** the fold check is clean with its output shown, the landing checks
pass, and the winning copy renders on the plain route.

## References

[references/sources.md](references/sources.md) credits the borrowed ideas and
their licences. Read it before changing the rules.
