#!/usr/bin/env python3
"""Test suite for coduo-flow. Stdlib unittest, no dependencies.

    python3 tests/test_flow.py

Covers the two script-level contracts (markdown subset, frontmatter shapes),
the checker's failure modes, and the two behaviours the eval found broken:
cross-note links, and flows that loop back.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SKILL = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(SKILL, "scripts"))

import flowmd
import frontmatter

CHECK = os.path.join(SKILL, "scripts", "check_flow.py")
BUILD = os.path.join(SKILL, "scripts", "build_flow.py")
SHELL = os.path.join(SKILL, "assets", "flow-shell.html")


def note(nid, node, kind="finding", dep=(), unl=(), extra="", body="# T\n\n## A section\n\nText.\n"):
    return (
        "---\nid: %s\ntitle: Title for %s\nnode: %s\nkind: %s\nstatus: proposed\n"
        "confidence: high\nsummary: A one sentence answer.\n"
        "depends_on: [%s]\nunlocks: [%s]\nupdated: 2026-08-22\n%s---\n\n%s"
        % (nid, nid, node, kind, ", ".join(dep), ", ".join(unl), extra, body)
    )


class Flow(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.dir)

    def write(self, name, text):
        with open(os.path.join(self.dir, name), "w") as f:
            f.write(text)

    def config(self, **kw):
        cfg = {"title": "T", "out": "flow.html"}
        cfg.update(kw)
        self.write("flow.json", json.dumps(cfg))

    def check(self):
        return subprocess.run([sys.executable, CHECK, self.dir], capture_output=True, text=True)

    def build(self):
        return subprocess.run([sys.executable, BUILD, self.dir], capture_output=True, text=True)

    def html(self):
        with open(os.path.join(self.dir, "flow.html")) as f:
            return f.read()

    def minimal(self):
        """Two notes, one edge — the smallest valid flow."""
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"]))
        self.write("02-b.md", note("b", "B", dep=["a"]))


# ------------------------------------------------- risks and questions
class TestOpenItems(Flow):
    """A risk and an open question are one frontmatter line each, split on the
    first colon like `facts`. The prefix is read only when it is entirely
    tokens we know — otherwise the whole sentence survives."""

    def test_severity_and_mitigation_are_read_from_the_prefix(self):
        import build_flow
        r = build_flow.parse_risk("high, mitigated: The cutover needs a second night.")
        self.assertEqual((r["sev"], r["mitigated"]), ("high", True))
        self.assertEqual(r["text"], "The cutover needs a second night.")

    def test_a_risk_with_no_prefix_keeps_its_whole_sentence(self):
        import build_flow
        r = build_flow.parse_risk("Postgres 17: the upgrade window slips a week.")
        self.assertEqual(r["text"], "Postgres 17: the upgrade window slips a week.")
        self.assertEqual((r["sev"], r["mitigated"]), ("medium", False))

    def test_question_prefix_is_a_deadline_and_answered_is_reserved(self):
        import build_flow
        q = build_flow.parse_question("week 1: Who owns the contract?")
        self.assertEqual((q["when"], q["answered"]), ("week 1", False))
        self.assertTrue(build_flow.parse_question("answered: Yes, in July.")["answered"])

    def test_a_long_head_is_the_question_not_a_deadline(self):
        import build_flow
        q = build_flow.parse_question("Who signs off the evidence pack: security or legal?")
        self.assertEqual(q["when"], "")
        self.assertIn("evidence pack", q["text"])

    def test_sections_render_and_link_back_to_their_note(self):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"], extra=(
            "risks:\n  - \"high: The lag window is untested.\"\n"
            "questions:\n  - \"week 1: Can the move run during the upgrade?\"\n")))
        self.write("02-b.md", note("b", "B", dep=["a"], extra=(
            "risks:\n  - \"low, mitigated: A late freeze forces rework.\"\n")))
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn('id="tab-risks"', html)
        self.assertIn('id="tab-questions"', html)
        self.assertIn("The lag window is untested.", html)
        # every row names the note it came from, and that link opens the panel
        self.assertIn('<button type="button" data-note="a">A</button>', html)
        self.assertIn('class="rows settled"', html)   # the mitigated one

    def test_quick_view_counts_what_is_still_open(self):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"], extra=(
            "risks:\n  - \"high: Unheld.\"\n  - \"low, mitigated: Held.\"\n"
            "questions:\n  - \"week 1: Open one?\"\n  - \"answered: Shut one? Yes.\"\n")))
        self.write("02-b.md", note("b", "B", dep=["a"]))
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn('<b class="hot">1</b>', html)          # 1 unmitigated risk
        self.assertIn("unmitigated risk<", html)             # singular
        self.assertIn("of 2 tracked", html)
        self.assertIn("1 answered", html)

    def test_no_open_items_means_no_quick_view_and_no_tabs(self):
        self.minimal()
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertNotIn('class="quick"', html)
        self.assertNotIn('role="tablist"', html)
        self.assertNotIn("{{", html)

    def test_tab_bar_appears_once_there_is_a_second_panel(self):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"], extra=(
            "questions:\n  - \"week 1: Anything?\"\n")))
        self.write("02-b.md", note("b", "B", dep=["a"]))
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn('role="tablist"', html)
        self.assertIn('data-tab="questions"', html)
        self.assertNotIn('data-tab="risks"', html)
        # the map is the first tab and stays visible with no script
        self.assertIn('<section class="tabpanel" id="tab-roadmap"', html)
        self.assertIn('id="tab-questions" role="tabpanel" aria-labelledby="tb-questions" hidden', html)

    def test_a_scalar_where_a_list_belongs_is_an_error(self):
        self.minimal()
        self.write("01-a.md", note("a", "A", unl=["b"], extra="risks: just one\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("must be a list", r.stderr)

    def test_a_risk_with_no_severity_warns(self):
        self.minimal()
        self.write("01-a.md", note("a", "A", unl=["b"], extra=(
            "risks:\n  - \"Something might go wrong.\"\n")))
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("names no severity", r.stderr)

    def test_a_question_without_a_question_mark_warns(self):
        self.minimal()
        self.write("01-a.md", note("a", "A", unl=["b"], extra=(
            "questions:\n  - \"week 1: Decide the owner.\"\n")))
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("not phrased as a question", r.stderr)


# --------------------------------------------------------------- markdown
class TestRespond(Flow):
    """The owner answers open questions on the page and sends them all with one
    Respond, as one comment anchored on the page header."""

    def build_with(self, questions):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"], extra="questions:\n%s" % "".join(
            '  - "%s"\n' % q for q in questions)))
        self.write("02-b.md", note("b", "B", dep=["a"]))
        self.assertEqual(self.build().returncode, 0)
        return self.html()

    def test_only_open_questions_take_an_answer(self):
        html = self.build_with(["code: Open one?", "answered: Shut one? Yes."])
        self.assertIn('<input class="qa" type="text" data-q="Q-1"', html)
        self.assertNotIn('data-q="Q-2"', html)
        # the copy inside the note panel stays read-only: one input per question
        self.assertEqual(html.count('class="qa"'), 1)
        self.assertIn('id="respond">Respond 0/1</button>', html)

    def test_respond_dialog_anchors_on_the_page_header(self):
        html = self.build_with(["code: Open one?"])
        self.assertIn('<header id="flow-head" data-comment-target>', html)
        self.assertIn('<dialog id="sheet"', html)
        self.assertIn('c.anchorFor($("#flow-head"))', html)
        self.assertIn('window.claude.use("comments")', html)
        self.assertNotIn("{{", html)

    def test_body_format_mirrors_the_comparison_page(self):
        html = self.build_with(["code: Open one?"])
        for line in ("`# Re: flow ${TITLE}`", '"## Answers"',
                     "`${k + 1}. [${a.handle}] ${a.question}${a.text ? \"\" : \"  _(not answered)_\"}`",
                     "`   \u2192 **${a.text}** \\`text\\``", '"   \u2192 **no answer** `none`"'):
            self.assertIn(line, html)

    def test_no_open_question_means_no_respond(self):
        html = self.build_with(["answered: Shut one? Yes."])
        self.assertNotIn('id="respond"', html)
        self.assertNotIn('id="sheet"', html)


RESPOND_PAGE = r"""
const { script, title, rows, store, type, send } = JSON.parse(require("fs").readFileSync(0, "utf8"));
const element = (more) => ({ textContent: "", value: "", disabled: false, on: {},
  addEventListener(name, run) { this.on[name] = run; }, showModal() {}, close() {}, ...more });
const inputs = rows.map((r) => {
  const parts = { ".txt": { textContent: r.text }, ".src [data-note]": { dataset: { note: r.note } } };
  return element({ dataset: { q: r.ref }, closest: () => ({ querySelector: (s) => parts[s] }) });
});
const found = { "#flow-head h1": element({ textContent: title }) };
globalThis.document = { querySelector: (s) => (found[s] ??= element()), querySelectorAll: () => inputs };
globalThis.localStorage = { getItem: (k) => store[k] ?? null,
  setItem: (k, v) => { store[k] = v; }, removeItem: (k) => { delete store[k]; } };
let posted = null;
const comments = { canSendToClaude: async () => "available", anchorFor: async () => ({}),
  sendToClaude: async ({ text }) => { if (send === "fail") throw { code: "rate_limited" }; posted = text; } };
globalThis.window = { claude: { use: async () => comments } };
(async () => {
  (0, eval)(script);
  const shown = Object.fromEntries(inputs.map((i) => [i.dataset.q, i.value]));
  for (const i of inputs) if (i.dataset.q in type) { i.value = type[i.dataset.q]; i.on.input(); }
  if (send) { await found["#respond"].on.click(); await found["#r-send"].on.click(); }
  console.log(JSON.stringify({ shown, store, posted, state: document.querySelector("#r-state").textContent }));
})();
"""


@unittest.skipUnless(shutil.which("node"), "needs node to run the page's script")
class TestRespondSavedAnswers(Flow):
    """The page's own script, run in Node on a stubbed DOM: a saved answer
    belongs to its question, and lasts until it is sent."""

    def open_page(self, a, b, store, type={}, send=None):
        self.config()
        for name, nid, questions in (("01-a.md", "a", a), ("02-b.md", "b", b)):
            self.write(name, note(nid, nid.upper(), extra="questions:\n%s" % "".join(
                '  - "code: %s"\n' % q for q in questions) if questions else ""))
        built = self.build()
        self.assertEqual(built.returncode, 0, built.stderr)
        html = self.html()
        tab = html[html.index('id="tab-questions"'):]
        rows = [{"text": text, "note": nid, "ref": ref} for text, nid, ref in re.findall(
            r'<p class="txt">([^<]*)</p><p class="src">.*?data-note="([^"]*)".*?class="qa"[^>]*data-q="([^"]*)"', tab)]
        self.assertEqual(len(rows), len(a) + len(b))
        script = html[html.index('<dialog id="sheet"'):].split("<script>")[1].split("</script>")[0]
        run = subprocess.run(["node", "-e", RESPOND_PAGE], capture_output=True, text=True, input=json.dumps(
            {"script": script, "title": "T", "rows": rows, "store": store, "type": type, "send": send}))
        self.assertEqual(run.returncode, 0, run.stderr)
        return json.loads(run.stdout)

    def test_a_renumbered_question_keeps_its_own_answer(self):
        store = self.open_page([], ["Which price?"], {}, type={"Q-1": "Nine dollars"})["store"]
        page = self.open_page(["Which name?"], ["Which price?"], store, send="ok")
        self.assertEqual(page["shown"], {"Q-1": "", "Q-2": "Nine dollars"})
        self.assertIn("1. [Q-1] Which name?  _(not answered)_", page["posted"])
        self.assertIn("2. [Q-2] Which price?\n   \u2192 **Nine dollars**", page["posted"])

    def test_a_reworded_question_starts_empty(self):
        store = self.open_page([], ["Which price?"], {}, type={"Q-1": "Nine dollars"})["store"]
        self.assertEqual(self.open_page([], ["Which currency?"], store)["shown"], {"Q-1": ""})

    def test_the_same_words_in_two_notes_are_two_questions(self):
        store = self.open_page([], ["Who owns it?"], {}, type={"Q-1": "Design"})["store"]
        page = self.open_page(["Who owns it?"], ["Who owns it?"], store)
        self.assertEqual(page["shown"], {"Q-1": "", "Q-2": "Design"})

    def test_a_good_send_clears_the_saved_answers(self):
        page = self.open_page([], ["Which price?"], {}, type={"Q-1": "Nine dollars"}, send="ok")
        self.assertIn("**Nine dollars**", page["posted"])
        self.assertEqual(page["store"], {})
        self.assertEqual(self.open_page([], ["Which price?"], page["store"])["shown"], {"Q-1": ""})

    def test_a_failed_send_keeps_the_saved_answers(self):
        page = self.open_page([], ["Which price?"], {}, type={"Q-1": "Nine dollars"}, send="fail")
        self.assertIn("Not sent", page["state"])
        self.assertEqual(self.open_page([], ["Which price?"], page["store"])["shown"], {"Q-1": "Nine dollars"})


class TestMarkdown(unittest.TestCase):
    def test_table_with_pipe_inside_code_span(self):
        out, _ = flowmd.render("| a | b |\n| --- | --- |\n| `x|y` | 1 |")
        self.assertIn("<td><code>x|y</code></td>", out)
        self.assertEqual(out.count("<td>"), 2)

    def test_sections_are_h2_only(self):
        _, secs = flowmd.render("# One\n\n## Two\n\n### Three\n\n## Four\n")
        self.assertEqual([s[1] for s in secs], ["Two", "Four"])

    def test_nested_list(self):
        out, _ = flowmd.render("- one\n- two\n  - deep\n")
        self.assertIn("<li>two<ul><li>deep</li></ul></li>", out)

    def test_html_is_escaped(self):
        out, _ = flowmd.render("<script>alert(1)</script>")
        self.assertNotIn("<script>", out)

    def test_balanced_blocks(self):
        out, _ = flowmd.render("> quote\n\n```py\nx=1\n```\n\n| a |\n| --- |\n| 1 |\n")
        for tag in ("blockquote", "pre", "table"):
            self.assertEqual(out.count("<" + tag), out.count("</" + tag + ">"), tag)


# ------------------------------------------------------------ frontmatter
class TestFrontmatter(unittest.TestCase):
    def test_inline_array(self):
        fm = frontmatter.parse("depends_on: [a, b]")
        self.assertEqual(fm["depends_on"], ["a", "b"])

    def test_array_wrapped_by_a_formatter(self):
        """Prettier wraps long arrays; unwrapped this silently read as empty."""
        fm = frontmatter.parse("depends_on:\n  [alpha, beta, gamma]")
        self.assertEqual(fm["depends_on"], ["alpha", "beta", "gamma"])

    def test_array_wrapped_one_per_line(self):
        fm = frontmatter.parse("unlocks:\n  [\n    alpha,\n    beta,\n  ]")
        self.assertEqual(fm["unlocks"], ["alpha", "beta"])

    def test_block_list(self):
        fm = frontmatter.parse('facts:\n  - "Price: $7"\n  - "Cap: 250"')
        self.assertEqual(fm["facts"], ["Price: $7", "Cap: 250"])

    def test_wrapped_scalar(self):
        fm = frontmatter.parse("summary: One sentence that\n  wrapped onto two lines.")
        self.assertEqual(fm["summary"], "One sentence that wrapped onto two lines.")


# ---------------------------------------------------------------- checker
class TestChecker(Flow):
    def test_valid_flow_passes(self):
        self.minimal()
        self.assertEqual(self.check().returncode, 0)

    def test_dangling_dependency(self):
        self.config()
        self.write("01-a.md", note("a", "A", dep=["ghost"]))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn('"ghost" does not exist', r.stderr)

    def test_one_way_edge(self):
        self.config()
        self.write("01-a.md", note("a", "A"))                 # no unlocks
        self.write("02-b.md", note("b", "B", dep=["a"]))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("unlocks is missing", r.stderr)

    def test_dependency_cycle(self):
        self.config()
        self.write("01-a.md", note("a", "A", dep=["b"], unl=["b"]))
        self.write("02-b.md", note("b", "B", dep=["a"], unl=["a"]))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("cycle", r.stderr)

    def test_kind_outside_vocabulary(self):
        self.config()
        self.write("01-a.md", note("a", "A", kind="insight"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("insight", r.stderr)

    def test_node_label_too_long(self):
        self.config()
        self.write("01-a.md", note("a", "A" * 40))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("card fits", r.stderr)

    def test_spine_must_be_a_real_edge(self):
        self.minimal()
        self.config(spine=["b", "a"])                          # backwards
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("spine", r.stderr)


# ----------------------------------------------------------------- build
class TestBuild(Flow):
    def test_builds_and_embeds_every_note(self):
        self.minimal()
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn('id="note-a"', html)
        self.assertIn('id="note-b"', html)

    def test_output_is_self_contained(self):
        self.minimal()
        self.build()
        self.assertNotIn('src="http', self.html())
        self.assertNotIn('href="http', self.html())

    def test_standfirst_is_rendered(self):
        self.minimal()
        self.build()
        self.assertIn("A one sentence answer.", self.html())

    def test_reference_kind_is_embedded_but_not_drawn(self):
        self.config(kinds={"finding": {"tone": "plain", "label": "F"},
                           "reference": {"tone": "none", "label": "R"}})
        self.write("01-a.md", note("a", "A"))
        self.write("02-src.md", note("src", "Sources", kind="reference"))
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn('id="note-src"', html)          # searchable
        self.assertNotIn('data-note="src"', html)     # not a card

    def test_cycle_is_named_not_hung(self):
        self.config()
        self.write("01-a.md", note("a", "A", dep=["b"], unl=["b"]))
        self.write("02-b.md", note("b", "B", dep=["a"], unl=["a"]))
        r = self.build()
        self.assertEqual(r.returncode, 1)
        self.assertIn("cycle", r.stderr)


# ------------------------------------------- fixes the eval run uncovered
class TestCrossNoteLinks(Flow):
    """A markdown link to another note must actually open it. Before the fix
    the shell listened on popstate only, its click handler required
    [data-note], and #notes was display:none — so the link was a dead click."""

    def test_shell_opens_a_hash_link_that_names_a_note(self):
        shell = open(SHELL).read()
        self.assertTrue("hashchange" in shell,
                        "shell must react to a hash change, not popstate alone")
        self.assertTrue('a[href^="#"]' in shell,
                        "shell must intercept anchor links that name a note")

    def test_rendered_cross_link_is_reachable(self):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"],
                                   body="# A\n\n## S\n\nSee [B](#b) for detail.\n"))
        self.write("02-b.md", note("b", "B", dep=["a"]))
        self.assertEqual(self.build().returncode, 0)
        self.assertIn('href="#b"', self.html())

    def test_section_rail_does_not_collide_with_note_ids(self):
        """Rail entries scroll within the panel; they must not be treated as
        note links, and must not depend on document-wide unique ids."""
        self.minimal()
        self.build()
        self.assertTrue("data-goto" in self.html(),
                        "rail entries should scroll by lookup inside the panel")


class TestLoopingFlows(Flow):
    """Real user flows loop — free tier -> banner -> paywall -> free tier.
    A loop edge is drawn but excluded from layering, so it neither creates a
    false cycle nor forces the author to leave a real path undrawn."""

    def test_loop_edge_is_allowed_and_drawn(self):
        self.config()
        self.write("01-a.md", note("a", "A", unl=["b"]))
        self.write("02-b.md", note("b", "B", dep=["a"], extra="loops_to: [a]\n"))
        r = self.check()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.build().returncode, 0)
        self.assertTrue("loop" in self.html().lower(), "loop edge should be drawn")

    def test_loop_target_must_exist(self):
        self.config()
        self.write("01-a.md", note("a", "A", extra="loops_to: [nowhere]\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("nowhere", r.stderr)


class TestTypography(Flow):
    """A's type structure — serif body, sans display, mono for data — carried
    on system fallbacks so the page still works with no network."""

    def test_type_roles_are_tokens(self):
        shell = open(SHELL).read()
        for token in ("--font-display", "--font-body", "--font-mono"):
            self.assertTrue(token in shell, token + " should be a token")

    def test_body_face_is_a_serif_with_real_fallbacks(self):
        shell = open(SHELL).read()
        self.assertTrue("Source Serif" in shell and "Georgia" in shell,
                        "serif body needs a named face and a system fallback")

    def test_self_contained_by_default(self):
        self.minimal()
        self.build()
        self.assertNotIn("fonts.googleapis.com", self.html())

    def test_webfonts_are_opt_in(self):
        self.config(webfonts=True)
        self.write("01-a.md", note("a", "A", unl=["b"]))
        self.write("02-b.md", note("b", "B", dep=["a"]))
        self.build()
        self.assertIn("fonts.googleapis.com", self.html())


class TestTimeline(Flow):
    """Epic-level order and dependency, drawn as a Gantt."""

    def gantt_flow(self):
        self.config(timeline={"units": 8, "unitLabel": "Week",
                              "bands": [{"from": 3, "to": 4, "label": "Away"}]},
                    spine=["a", "b"])
        self.write("01-a.md", note("a", "A", unl=["b"], extra="start: 1\nlength: 2\n"))
        self.write("02-b.md", note("b", "B", dep=["a"], extra="start: 3\nlength: 4\n"))

    def test_gantt_renders_when_timeline_configured(self):
        self.gantt_flow()
        self.assertEqual(self.check().returncode, 0, self.check().stderr)
        self.assertEqual(self.build().returncode, 0)
        html = self.html()
        self.assertIn("gantt", html.lower())
        self.assertIn("Away", html)

    def test_done_note_without_start_is_a_shipped_row(self):
        self.gantt_flow()
        self.write("03-c.md", note("c", "C", extra="status: validated\n").replace("status: proposed\n", "", 1))
        self.build()
        html = self.html()
        self.assertIn('<details class="gantt-sec"><summary class="gantt-group">Shipped <span>1</span>', html)
        self.assertNotIn("<details open", html)
        self.assertIn('class="bar e-done" data-note="c"', html)

    def test_schedule_splits_by_milestone(self):
        self.config(timeline={"units": 8}, milestones={"m1": "First", "m2": "Second"})
        self.write("01-a.md", note("a", "A", unl=["b"], extra="start: 1\nlength: 2\nmilestone: m1\n"))
        self.write("02-b.md", note("b", "B", dep=["a"], extra="start: 3\nlength: 4\nmilestone: m2\n"))
        self.build()
        html = self.html()
        self.assertIn('class="gantt-group">First <span>1</span>', html)
        self.assertIn('class="gantt-group">Second <span>1</span>', html)

    def open_pill_flow(self, **cfg):
        self.config(timeline={"units": 8}, **cfg)
        self.write("01-a.md", note("a", "A", extra="start: 1\nlength: 2\nmilestone: m1\nepics: [68]\n"
                   "questions:\n  - \"code: Q?\"\n"))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {"68": {
            "number": 68, "title": "E", "state": "open", "stateReason": "", "url": "https://x/68",
            "subIssues": [{"number": 680, "title": "c", "state": "open", "url": "https://x/680"}]}}}))
        self.build()
        return self.html()

    def test_open_tickets_pill_is_one_pill_in_the_milestone_row(self):
        html = self.open_pill_flow(milestones={"m1": "First", "m2": "Second"})
        self.assertEqual(html.count("<b data-open-count>"), 1)
        row = html.split('class="filterbar msbar"')[1].split("</div>")[0]
        self.assertIn("<b data-open-count>", row)
        # every tab's rows carry the ids the one counter reads
        for tab in ("roadmap", "schedule", "questions"):
            panel = html.split('id="tab-%s"' % tab)[1].split('class="tabpanel"')[0]
            self.assertIn('data-open="680"', panel, tab)

    def test_open_tickets_pill_without_milestones_sits_alone_in_the_row(self):
        html = self.open_pill_flow()
        self.assertEqual(html.count("<b data-open-count>"), 1)
        self.assertIn('class="filterbar msbar"><ul class="tally pill">', html)

    def test_no_shipped_group_without_done_notes(self):
        self.gantt_flow()
        self.build()
        self.assertNotIn('class="gantt-group"', self.html())

    def test_no_gantt_without_timing(self):
        self.minimal()
        self.build()
        self.assertNotIn('class="gantt"', self.html())

    def test_spine_rows_are_marked_critical(self):
        self.gantt_flow()
        self.build()
        self.assertIn("bar crit", self.html())

    def test_bar_beyond_the_timeline_is_an_error(self):
        self.config(timeline={"units": 4, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="start: 3\nlength: 9\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("timeline", r.stderr.lower())

    def test_length_requires_start(self):
        self.config(timeline={"units": 6, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="length: 2\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)


class TestEpics(Flow):
    """The tracker join. `epics.json` is written by sync_epics.py, which is the
    only part of this skill that touches the network; everything below reads it
    off disk, so the build stays offline and a rebuild stays deterministic."""

    def epic_flow(self, state="closed", with_sidecar=True):
        self.config(timeline={"units": 8, "unitLabel": "Week"},
                    issueUrl="https://example.test/issues/")
        self.write("01-a.md", note("a", "A", unl=["b"], extra="start: 1\nlength: 2\nepic: 68\n"))
        self.write("02-b.md", note("b", "B", dep=["a"], extra="start: 3\nlength: 2\n"))
        if with_sidecar:
            self.write("epics.json", json.dumps({
                "repo": "o/r",
                "epics": {"68": {"number": 68, "title": "The epic", "state": state,
                                 "url": "https://example.test/issues/68",
                                 "subIssues": [{"number": 71, "title": "A child",
                                                "state": "closed",
                                                "url": "https://example.test/issues/71"}]}},
            }))

    def test_closed_epic_paints_its_bar_green(self):
        self.epic_flow()
        self.assertEqual(self.build().returncode, 0)
        self.assertIn('class="bar e-done"', self.html())

    def test_open_epic_keeps_the_ordinary_bar(self):
        self.epic_flow(state="open")
        self.build()
        html = self.html()
        # `e-done` also appears in the stylesheet and the legend, so the
        # assertion has to name the bar's own class list or it passes for free.
        self.assertNotIn('class="bar e-done"', html)
        self.assertIn('class="bar"', html)

    def test_a_note_with_no_epic_draws_hatched(self):
        self.epic_flow()
        self.build()
        self.assertIn('class="bar e-none"', self.html())

    def test_the_epic_and_its_children_are_linked_from_the_note(self):
        self.epic_flow()
        self.build()
        html = self.html()
        self.assertIn("https://example.test/issues/68", html)
        self.assertIn("https://example.test/issues/71", html)
        self.assertIn("A child", html)

    def test_a_closed_epic_counts_as_done_on_the_roadmap(self):
        """The note's own status is `proposed`. The tracker outranks it."""
        self.epic_flow()
        self.build()
        html = self.html()
        self.assertIn('data-note="a" data-cats="none" data-done="1"', html)
        self.assertIn('data-note="b" data-cats="none" data-done="0"', html)

    def test_no_sidecar_is_not_an_error(self):
        """A flow whose work is not on a tracker never runs the sync."""
        self.epic_flow(with_sidecar=False)
        self.assertEqual(self.check().returncode, 0)
        self.assertEqual(self.build().returncode, 0)
        self.assertNotIn('class="bar e-done"', self.html())

    def test_epic_missing_from_the_sidecar_warns(self):
        self.epic_flow(with_sidecar=False)
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("sync_epics", r.stderr)

    def test_closed_as_not_planned_is_not_shipped(self):
        """GitHub gives an abandoned epic the same `state` as a shipped one."""
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="start: 1\nlength: 2\nepic: 68\n"))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {"68": {
            "number": 68, "title": "Dropped", "state": "closed",
            "stateReason": "not_planned", "url": "https://example.test/i/68",
            "subIssues": []}}}))
        self.build()
        html = self.html()
        self.assertNotIn('class="bar e-done"', html)
        self.assertIn("not planned", html)

    def test_scalar_epic_with_a_list_value_is_read_as_a_list(self):
        """`epic: [68, 70]` under the legacy key is still a list of two, not an
        error — a card holds the epics it accumulates."""
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="start: 1\nepics: [68, 70]\n"))
        self.assertEqual(self.build().returncode, 0)

    def test_a_non_numeric_epic_is_an_error(self):
        self.config(timeline={"units": 4, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="start: 1\nepic: ladderboard\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("issue number", r.stderr)


class TestVocabulary(Flow):
    """A kind is a noun. The two mistakes below only show up on screen, weeks
    after the vocabulary was written."""

    def test_a_lifecycle_kind_warns(self):
        self.config(kinds={"shipped": {"tone": "plain", "label": "Shipped"}})
        self.write("01-a.md", note("a", "A", kind="shipped"))
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("lifecycle state", r.stderr)

    def test_a_lifecycle_label_warns_even_with_a_noun_key(self):
        self.config(kinds={"x": {"tone": "plain", "label": "Not built"}})
        self.write("01-a.md", note("a", "A", kind="x"))
        self.assertIn("lifecycle state", self.check().stderr)

    def test_two_used_kinds_sharing_a_tone_warn(self):
        self.config(kinds={"screen": {"tone": "plain", "label": "Screen"},
                           "page": {"tone": "plain", "label": "Page"}})
        self.write("01-a.md", note("a", "A", kind="screen", unl=["b"]))
        self.write("02-b.md", note("b", "B", kind="page", dep=["a"]))
        self.assertIn("identical swatches", self.check().stderr)

    def test_an_unused_default_kind_is_not_linted(self):
        """`kinds` is the defaults merged with the flow's own. An unused
        default draws no card and appears in no legend."""
        self.config(kinds={"screen": {"tone": "plain", "label": "Screen"}})
        self.write("01-a.md", note("a", "A", kind="screen"))
        r = self.check()
        self.assertNotIn("identical swatches", r.stderr)
        self.assertNotIn("lifecycle state", r.stderr)

    def test_a_noun_vocabulary_is_silent(self):
        self.config(kinds={"screen": {"tone": "plain", "label": "Screen"},
                           "decision": {"tone": "warn", "label": "Decision"}})
        self.write("01-a.md", note("a", "A", kind="screen", unl=["b"]))
        self.write("02-b.md", note("b", "B", kind="decision", dep=["a"]))
        r = self.check()
        self.assertNotIn("lifecycle state", r.stderr)
        self.assertNotIn("identical swatches", r.stderr)


class TestManyEpics(Flow):
    """A card is a durable thing; the epics it accumulates over its life are a
    list. One epic per card was the same category error as a lifecycle kind -
    a transient value stapled to a permanent noun."""

    def with_epics(self, states):
        """states: {num: state}. Builds a one-note flow whose note names them all."""
        nums = ", ".join(str(n) for n in states)
        self.config(timeline={"units": 8, "unitLabel": "Week"},
                    doneStatuses=["validated"])
        self.write("01-a.md", note("a", "A",
                   extra="start: 1\nlength: 2\nexecutor: unattended\nepics: [%s]\n" % nums))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {
            str(n): {"number": n, "title": "E%d" % n, "state": st,
                     "stateReason": "", "url": "https://x/%d" % n,
                     "subIssues": [{"number": n * 10, "title": "child",
                                    "state": st, "url": "https://x/%d0" % n}]}
            for n, st in states.items()}}))

    def test_a_list_of_epics_builds(self):
        self.with_epics({68: "closed", 91: "open"})
        self.assertEqual(self.check().returncode, 0, self.check().stderr)
        self.assertEqual(self.build().returncode, 0)

    def test_a_shipped_epic_builds_the_card_even_with_an_open_one(self):
        """Settings shipped as #69; #91 opening does not un-build it."""
        self.with_epics({68: "closed", 91: "open"})
        self.build()
        html = self.html()
        self.assertIn('class="bar x-unattended e-done"', html)
        self.assertIn('data-note="a" data-cats="none" data-done="1"', html)

    def test_all_open_epics_is_in_progress_not_unbuilt(self):
        self.with_epics({91: "open", 92: "open"})
        self.build()
        html = self.html()
        # The bar is the plain executor fill: not green (nothing shipped) and
        # not hatched (work is filed, just not done).
        self.assertIn('class="bar x-unattended"', html)
        self.assertNotIn('class="bar x-unattended e-done"', html)
        self.assertNotIn('class="bar x-unattended e-none"', html)
        self.assertIn('<g id="node-a" class="node" data-note="a"', html)  # no unbuilt class

    def test_the_panel_lists_every_epic_and_its_children(self):
        self.with_epics({68: "closed", 91: "open"})
        self.build()
        html = self.html()
        for frag in ("https://x/68", "https://x/91", "https://x/680", "https://x/910"):
            self.assertIn(frag, html)

    def test_two_open_epics_do_not_error(self):
        """The old build refused [68, 70]; that refusal is gone."""
        self.with_epics({68: "open", 70: "open"})
        self.assertEqual(self.build().returncode, 0)

    def test_legacy_singular_epic_still_works(self):
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A",
                   extra="start: 1\nlength: 2\nexecutor: unattended\nepic: 68\n"))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {"68": {
            "number": 68, "title": "E", "state": "closed", "stateReason": "",
            "url": "https://x/68", "subIssues": []}}}))
        self.build()
        self.assertIn('class="bar x-unattended e-done"', self.html())

    def test_both_epic_and_epics_is_an_error(self):
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="epic: 68\nepics: [69]\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("both", r.stderr.lower())

    def test_a_non_numeric_entry_in_the_list_errors(self):
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="epics: [68, ladder]\n"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("issue number", r.stderr)


class TestUnbuilt(Flow):
    """"Nobody has written an epic for this" is read off the tracker, never
    declared as a kind - a kind that means "not built" stops being true the day
    the work lands."""

    def tracked_flow(self, second_extra="start: 3\nlength: 2\n"):
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", unl=["b"],
                                   extra="start: 1\nlength: 2\nepic: 68\n"))
        self.write("02-b.md", note("b", "B", dep=["a"], extra=second_extra))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {"68": {
            "number": 68, "title": "T", "state": "open", "stateReason": "",
            "url": "https://example.test/i/68", "subIssues": []}}}))

    def test_scheduled_work_with_no_epic_is_drawn_unbuilt(self):
        self.tracked_flow()
        self.build()
        html = self.html()
        self.assertIn('<g id="node-b" class="node unbuilt" data-note="b"', html)
        self.assertIn('data-note="a"', html)
        self.assertNotIn('<g id="node-a" class="node unbuilt" data-note="a"', html)

    def test_a_note_off_the_timeline_is_never_unbuilt(self):
        """A screen that shipped before the map existed has no epic and no
        start. Marking it unbuilt would be the whole map wrong."""
        self.tracked_flow(second_extra="")
        self.build()
        self.assertNotIn('class="node unbuilt"', self.html())

    def test_done_work_with_no_epic_is_never_unbuilt(self):
        self.tracked_flow(second_extra="start: 3\nlength: 2\n")
        t = flowio_read = open(os.path.join(self.dir, "02-b.md")).read()
        self.write("02-b.md", t.replace("status: proposed", "status: validated"))
        self.build()
        self.assertNotIn('class="node unbuilt"', self.html())

    def test_a_flow_that_uses_no_epics_is_untouched(self):
        """A decision map or a plain roadmap must not suddenly go red."""
        self.config(timeline={"units": 8, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", unl=["b"], extra="start: 1\nlength: 2\n"))
        self.write("02-b.md", note("b", "B", dep=["a"], extra="start: 3\nlength: 2\n"))
        self.build()
        self.assertNotIn('class="node unbuilt"', self.html())

    def test_the_legend_names_it(self):
        self.tracked_flow()
        self.build()
        self.assertIn("No epic written yet", self.html())


class TestBuiltContradiction(Flow):
    """A card cannot be red for "not built" and dimmed as built at once. It is
    always a data problem - the kind was never updated when the work settled -
    and nothing else in the toolchain can see it."""

    def gap_kinds(self, **kw):
        kw.setdefault("kinds", {"gap": {"tone": "danger", "label": "Not built"},
                                "finding": {"tone": "plain", "label": "Finding"}})
        self.config(**kw)

    def test_a_done_status_on_a_not_built_card_warns(self):
        self.gap_kinds(doneStatuses=["decided"])
        self.write("01-a.md", note("a", "A", kind="gap").replace(
            "status: proposed", "status: decided"))
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("Dim what is built", r.stderr)

    def test_a_closed_epic_on_a_not_built_card_warns(self):
        self.gap_kinds(doneStatuses=["validated"])
        self.write("01-a.md", note("a", "A", kind="gap", extra="epic: 68\n"))
        self.write("epics.json", json.dumps({"repo": "o/r", "epics": {"68": {
            "number": 68, "title": "T", "state": "closed", "stateReason": "",
            "url": "https://example.test/i/68", "subIssues": []}}}))
        r = self.check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("closed epic", r.stderr)

    def test_an_ordinary_done_card_is_silent(self):
        """Only danger-toned kinds assert a state the done switch can contradict."""
        self.gap_kinds(doneStatuses=["decided"])
        self.write("01-a.md", note("a", "A", kind="finding").replace(
            "status: proposed", "status: decided"))
        self.assertNotIn("Dim what is built", self.check().stderr)

    def test_a_not_built_card_that_is_not_done_is_silent(self):
        self.gap_kinds(doneStatuses=["validated"])
        self.write("01-a.md", note("a", "A", kind="gap"))
        self.assertNotIn("Dim what is built", self.check().stderr)


class TestRobustness(Flow):
    """Findings from the two-axis review."""

    def run_in_c_locale(self, script):
        env = dict(os.environ, LC_ALL="C", LANG="C", PYTHONUTF8="0",
                   PYTHONCOERCECLOCALE="0")
        return subprocess.run([sys.executable, script, self.dir],
                              capture_output=True, text=True, env=env)

    def test_non_ascii_note_survives_a_c_locale(self):
        """Notes are full of em dashes. Reading them without an explicit
        encoding raises UnicodeDecodeError, which subclasses ValueError — so it
        used to surface as the wholly false 'no frontmatter block'."""
        self.config()
        self.write("01-a.md", note("a", "A", body="# A \u2014 dash\n\n## S \u2014 here\n\nText \u2014 more.\n"))
        r = self.run_in_c_locale(CHECK)
        self.assertEqual(r.returncode, 0, r.stderr)
        r = self.run_in_c_locale(BUILD)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("no frontmatter", r.stderr)

    def test_checker_rejects_a_tone_the_builder_cannot_draw(self):
        """check_flow gates the build, so a kind the builder would KeyError on
        has to fail here rather than there."""
        self.config(kinds={"finding": {"tone": "accent", "label": "F"}})
        self.write("01-a.md", note("a", "A"))
        r = self.check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("accent", r.stderr)

    def test_start_without_length_is_still_drawn(self):
        """The checker accepted start with no length; the builder dropped the
        row silently. One unit is the honest default."""
        self.config(timeline={"units": 5, "unitLabel": "Week"})
        self.write("01-a.md", note("a", "A", extra="start: 2\n"))
        self.assertEqual(self.check().returncode, 0)
        self.assertEqual(self.build().returncode, 0)
        self.assertIn('class="gantt-row"', self.html())



class TestSwimlanes(Flow):
    SW = {"columns": [{"id": "built", "name": "Built"}, {"id": "next", "name": "Next"}],
          "rows": [{"id": "app", "name": "App"}], "line": "next"}

    def test_tab_only_when_filled_and_bad_names_fail(self):
        self.config(swimlanes=self.SW)
        self.write("01-a.md", note("a", "A", extra="area: app\ncolumn: built\n"))
        self.write("02-b.md", note("b", "B"))
        self.assertEqual(self.check().returncode, 0, self.check().stdout)
        self.assertEqual(self.build().returncode, 0)
        self.assertIn('id="tab-swimlanes"', self.html())
        self.assertIn('data-note="a"', self.html().split('id="tab-swimlanes"')[1])
        self.write("01-a.md", note("a", "A", extra="area: app\ncolumn: nope\n"))
        r = self.check()
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("column", r.stdout + r.stderr)
        self.write("01-a.md", note("a", "A", extra="area: nowhere\ncolumn: built\n"))
        self.assertNotEqual(self.check().returncode, 0)

    def test_no_block_no_tab(self):
        self.config()
        self.write("01-a.md", note("a", "A"))
        self.assertEqual(self.build().returncode, 0)
        self.assertNotIn("tab-swimlanes", self.html())
        self.write("01-a.md", note("a", "A", extra="area: app\ncolumn: built\n"))
        self.assertNotEqual(self.check().returncode, 0)


class TestPathWithStandardTabs(Flow):
    """One map can hold topics for User path and Swimlanes beside launch cards
    for Roadmap, Schedule, Open questions and Risks: all six tabs, one folder."""

    def test_all_six_tabs_render_and_topics_stay_off_the_roadmap(self):
        self.config(
            kinds={"topic": {"tone": "none", "label": "Topic"}},
            path={"steps": [{"id": "s1", "name": "Step"}], "areas": [{"id": "app", "name": "App"}]},
            swimlanes={"columns": [{"id": "built", "name": "Built"}]},
            timeline={"units": 4, "unitLabel": "step"})
        self.write("01-t.md", note("t-a", "Topic A", kind="topic",
                                   extra="step: s1\narea: app\ncolumn: built\n"))
        self.write("41-x.md", note("x", "Card X", unl=["y"], extra="start: 1\nlength: 2\n"
                                   "questions:\n  - \"code: Does it ship?\"\n"
                                   "risks:\n  - \"high, code: It slips.\"\n"))
        self.write("42-y.md", note("y", "Card Y", dep=["x"], extra="start: 3\nlength: 1\n"))
        self.assertEqual(self.check().returncode, 0, self.check().stdout)
        self.assertEqual(self.build().returncode, 0)
        h = self.html()
        for tab in ("path", "roadmap", "schedule", "swimlanes", "questions", "risks"):
            self.assertIn('data-tab="%s"' % tab, h, tab)
        roadmap = h.split('id="tab-roadmap"')[1].split('id="tab-')[0]
        self.assertIn("node-x", roadmap)
        self.assertNotIn("node-t-a", roadmap)
        self.assertIn('data-note="t-a"', h.split('id="tab-path"')[1])
        self.assertIn('data-note="t-a"', h.split('id="tab-swimlanes"')[1])


# ------------------------------------------------- hostile note text
class TestHostileText(Flow):
    """A map gets shared, and its text comes from notes and tracker titles, so
    none of that text may become script."""

    def test_a_title_cannot_close_the_search_script(self):
        self.config()
        self.write("01-a.md", note("a", "A").replace("Title for a", "</script><b>x"))
        self.assertEqual(self.build().returncode, 0)
        self.assertNotIn("</script><b>", self.html())

    def test_bad_ids_are_refused_by_check_and_build(self):
        self.config()
        self.write("01-a.md", note('a"><b>', "A"))
        self.assertIn("letters, digits", self.check().stderr)
        self.assertIn("letters, digits", self.build().stderr)

    def test_only_web_links_render(self):
        for bad in ("javascript:alert(1)", "JaVaScRiPt:x", "\x01javascript:x", "data:text/html,x",
                    '`"onclick=x y=`'):
            self.assertNotIn("<a ", flowmd.inline("[go](%s)" % bad))
        for good in ("https://a.b/c", "http://a.b", "mailto:a@b.c", "#note", "other/page.html"):
            self.assertIn("<a ", flowmd.inline("[go](%s)" % good))

    def test_a_note_cannot_forge_the_renderers_markers(self):
        for marker in ("\x01", "\x000\x00"):
            html, _ = flowmd.render("- %s<img src=x>\n" % marker)
            self.assertIn("&lt;img", html)

    def test_a_quote_in_a_title_cannot_leave_its_attribute(self):
        self.config()
        self.write("01-a.md", note("a", "A").replace("Title for a", 'x" onmouseover="y'))
        self.assertEqual(self.build().returncode, 0)
        self.assertNotIn('x" onmouseover=', self.html())

    def test_a_template_token_in_a_note_stays_text(self):
        self.config()
        self.write("01-a.md", note("a", "A", body="# T\n\n{{SEARCH}}\n"))
        self.assertEqual(self.build().returncode, 0)
        self.assertIn("<p>{{SEARCH}}</p>", self.html())

    def test_out_cannot_leave_the_folder(self):
        self.minimal()
        outside = self.dir + "-out.html"
        for out in ("../" + os.path.basename(outside), outside):
            self.config(out=out)
            self.assertIn("outside the flow folder", self.build().stderr)
            self.assertFalse(os.path.exists(outside))


if __name__ == "__main__":
    unittest.main(verbosity=2)
