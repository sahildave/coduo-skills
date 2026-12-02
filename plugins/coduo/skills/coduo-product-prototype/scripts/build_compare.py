#!/usr/bin/env python3
"""Build the owner's comparison page from compare.json.

    python3 build_compare.py <compare.json> <out.html>

compare.json:
  {"title": "Two to four words", "product": "Product name",
   "questions": [{"handle": "Q-4", "question": "Which row style?",
                  "note": "optional one line",
                  "variants": [{"label": "A", "html": "variants/q4-a.html"},
                               {"label": "B", "image": "variants/q4-b.png"}]}]}

Variant paths are relative to out.html and are published beside it, so the
page references them as written. Each question becomes a radio group (one pick
or "None of these", plus a note), and one Respond sends every pick as a single
comment; the body format is in references/owner-review.md. Every section and
variant carries a stable id, data-comment-target, data-q and data-variant
keyed by handle and label, so a comment anchors there, never on selected words.
Stdlib only.
"""
import json
import os
import re
import sys
from html import escape

FRAME_HEIGHT = 720
SHELL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "compare-shell.html")


def fail(msg):
    sys.exit(f"build_compare: {msg}")


def slug(text):
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def variant_html(q, v, out_dir, qid):
    label = v.get("label")
    if not label:
        fail(f"{q['handle']}: a variant has no label")
    kinds = [k for k in ("html", "image") if v.get(k)]
    if len(kinds) != 1:
        fail(f"{q['handle']} {label}: give exactly one of html or image")
    path = v[kinds[0]]
    if re.match(r"^[a-z]+:|^/", path):
        fail(f"{q['handle']} {label}: {path} must be a relative path")
    if not os.path.isfile(os.path.join(out_dir, path)):
        fail(f"{q['handle']} {label}: {path} not found beside {out_dir}")
    key = slug(label)
    src, alt = escape(path), escape(f"{q['handle']} {label}")
    body = (f'<iframe src="{src}" title="{alt}" loading="lazy"></iframe>' if kinds[0] == "html"
            else f'<img src="{src}" alt="{alt}">')
    return (f'<figure id="{qid}--{key}" data-comment-target data-q="{escape(q["handle"])}" data-variant="{key}">'
            f'<figcaption><label class="pick"><input type="radio" name="pick-{qid}" value="{key}" '
            f'data-label="{escape(label)}"><span>{escape(label)}</span></label></figcaption>{body}</figure>')


def section(q, out_dir):
    for key in ("handle", "question", "variants"):
        if not q.get(key):
            fail(f"a question is missing {key}")
    keys = [slug(v.get("label") or "") for v in q["variants"]]
    for k in keys:
        if k == "none" or (k and keys.count(k) > 1):
            fail(f"{q['handle']}: variant labels must be distinct and not 'none', got {keys}")
    qid = slug(q["handle"])
    handle = escape(q["handle"])
    note = f'<p class="note">{escape(q["note"])}</p>' if q.get("note") else ""
    figs = "\n".join(variant_html(q, v, out_dir, qid) for v in q["variants"])
    answer = (f'<div class="answer"><label class="none"><input type="radio" name="pick-{qid}" value="none" '
              f'data-label="None of these">None of these</label>'
              f'<input type="text" aria-label="Note for {handle}" placeholder="Note" maxlength="280"></div>')
    return (f'<section id="{qid}" data-comment-target data-q="{handle}"><h2><span class="handle">{handle}</span>'
            f'<span class="qtext">{escape(q["question"])}</span></h2>{note}<div class="variants">\n{figs}\n</div>{answer}</section>')


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    src, out = sys.argv[1], sys.argv[2]
    with open(src, encoding="utf-8") as f:
        data = json.load(f)
    title = (data.get("title") or "").strip()
    if not 2 <= len(title.split()) <= 4:
        fail(f"title must be two to four words, got {title!r}")
    if not data.get("product"):
        fail("product is missing")
    if not data.get("questions"):
        fail("questions is empty")
    ids = [slug(q.get("handle") or "") for q in data["questions"]]
    if len(set(ids)) != len(ids):
        fail(f"question handles must be distinct, got {ids}")
    out_dir = os.path.dirname(os.path.abspath(out))
    values = {
        "TITLE": escape(title),
        "PRODUCT": escape(data["product"]),
        "FRAME_HEIGHT": str(FRAME_HEIGHT),
        "SECTIONS": "\n".join(section(q, out_dir) for q in data["questions"]),
    }
    with open(SHELL, encoding="utf-8") as f:
        shell = f.read()
    # One pass, so a {{TOKEN}} typed in a question stays text.
    page = re.sub(r"\{\{([A-Z_]+)\}\}", lambda m: values[m.group(1)], shell)
    with open(out, "w", encoding="utf-8") as f:
        f.write(page)
    n = sum(len(q["variants"]) for q in data["questions"])
    print(f"wrote {out}: {len(data['questions'])} questions, {n} variants")


if __name__ == "__main__":
    main()
