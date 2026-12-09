#!/usr/bin/env python3
import json
import pathlib
import re
import shlex
import sys

SECRET_NAMES = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "secret-names"
SECRET_NAMES_COMMAND = f"{SECRET_NAMES} --env E --path P --project ID [KEY]..."
TEXT_ONLY = "If this is only text (a commit message, a doc, a search pattern), put it in a file first."

HEREDOC = re.compile(r"<<-?\s*(['\"]?)(\w+)\1[^\n]*\n.*?\n\s*\2\b", re.DOTALL)
LINE_CONTINUATION = re.compile(r"\\\n")
QUOTED = re.compile(r"'[^']*'|\"(?:[^\"\\]|\\.)*\"")
WRAPPERS = r"(?:(?:time|command|exec|sudo|npx)\s+)*"
STATEMENT_START = (
    r"(?:^|[;&|(\n`{]|\$\(|\b(?:then|do|else)\s)\s*(?:[A-Za-z_][A-Za-z0-9_]*=\S*\s+)*" + WRAPPERS + r"(?:\S*/)?"
)
STATEMENT_REST = r"((?:(?!&&|\|\||[;\n]).)*)"
INFISICAL = re.compile(STATEMENT_START + r"infisical\s+" + STATEMENT_REST)
ENV_DUMP = re.compile(STATEMENT_START + r"(?:env|printenv|set)\s*(?:2>&1\s*)?(?=$|[;\n|>&)`])" + STATEMENT_REST)
GLOBAL_FLAGS_WITH_VALUE = {"--domain", "--log-level", "-l", "--org", "--profile", "--log-format", "--log-destination"}
SECRETS_SUBCOMMANDS = {"get", "set", "delete", "folders", "generate-example-env", "agent-proxy", "export"}
STDOUT_TO_FILE = re.compile(r"(?<!2)>(?!&)")
NAMES_ONLY_PIPE = re.compile(r"^\s*\|\s*(?:sort\s*\|\s*)?(?:cut\b[^|;]*-f\s*1\b|wc\b|grep\s+-c\b)")
RUN_CHILD = re.compile(r"\s--\s+(.*)|\s(?:--command|-c)[=\s]+(.*)", re.DOTALL)
CHILD_DUMPS_ENV = re.compile(
    r"^\s*printenv\b|^\s*set\s*(?:$|[|>])|(?:^|[\s'\"/])(?:env|printenv)\s*(?:2>&1\s*)?(?:$|['\"|;>])"
)
PRINTS_VARIABLE = re.compile(r"\b(?:echo|printf)\b([^|;&\n]*)")
VARIABLE = re.compile(r"\$\{?[A-Za-z_]")
PRESENCE_CHECK = re.compile(r"\$\{(?:#\w+|\w+:\+[^}]*)\}")
SINGLE_QUOTED = re.compile(r"'[^']*'")
PRINT_STATEMENT = re.compile(STATEMENT_START + r"(?:echo|printf)\b" + STATEMENT_REST)
UNPIPED_CAPTURE = re.compile(r"(?:\$\(|`)\s*" + WRAPPERS + r"(?:\S*/)?infisical\s+([^)`|]*)[)`]")
VALUE_SUBCOMMANDS = {"list", "get", "export"}
FILE_READERS = r"(cat|head|tail|less|more|bat|grep|rg)\b"
ENV_FILE_READ = re.compile(STATEMENT_START + FILE_READERS + STATEMENT_REST)
ENV_FILE = re.compile(r"(?:\S*/)?\.env(?:\.(?!example|sample|template|schema)[\w.*-]*)?\*?")
PRINTS_NO_MATCHED_LINE = re.compile(r"\s-[A-Za-z]*[qcl]\b|\s--(?:quiet|count|files-with-matches)\b")


def refuse(what, instead):
    sys.stderr.write(f"Blocked by the secret-print hook: {what}\n{instead}\n{TEXT_ONLY}\n")
    sys.exit(2)


def mask(pattern, command):
    return pattern.sub(lambda quoted: quoted.group(0)[0] + "x" * (len(quoted.group(0)) - 2) + quoted.group(0)[-1], command)


def is_captured(masked, position, masked_rest):
    before = masked[:position]
    inside_substitution = "$(" in before and before.count("(") > before.count(")")
    closes_substitution = "$(" in before and masked_rest.count(")") > masked_rest.count("(")
    return inside_substitution or closes_substitution or before.count("`") % 2 == 1


def is_piped(masked_rest):
    return re.search(r"\|(?!\|)", masked_rest) is not None


def subcommand_of(masked_rest):
    words = masked_rest.split("|")[0].split()
    if "--help" in words or "-h" in words:
        return None
    while words and words[0].startswith("-"):
        flag = words.pop(0)
        if flag in GLOBAL_FLAGS_WITH_VALUE and words:
            words.pop(0)
    if words and words[0] == "secrets-manager":
        words.pop(0)
    if not words:
        return None
    if words[0] == "secrets":
        return next((word for word in words[1:] if word in SECRETS_SUBCOMMANDS), "list")
    return words[0]


def check_infisical_run(rest):
    child_match = RUN_CHILD.search(rest)
    if not child_match:
        return
    child = child_match.group(1) or child_match.group(2)
    if CHILD_DUMPS_ENV.search(child):
        refuse(
            "`infisical run -- env` prints every injected value.",
            f"To see which keys a path holds, run: {SECRET_NAMES_COMMAND}",
        )
    for printed in PRINTS_VARIABLE.finditer(child):
        text = printed.group(1)
        after = child[printed.end():]
        goes_elsewhere = after.startswith("|") or STDOUT_TO_FILE.search(text + after[:2])
        if VARIABLE.search(PRESENCE_CHECK.sub("", text)) and not goes_elsewhere:
            refuse(
                "this echoes an injected secret into your output.",
                "Pipe it straight into the command that needs it, or let the program read it from its environment.\n"
                "To check it is set, print ${KEY:+set} or its length ${#KEY}.",
            )


def check_infisical(rest, masked_rest, captured):
    subcommand = subcommand_of(masked_rest)
    if subcommand == "list":
        refuse(
            "a bare `infisical secrets` prints every value at the path.",
            f"For names, run: {SECRET_NAMES_COMMAND}\n"
            "For one value, capture it: X=$(infisical secrets get KEY --plain --silent ...)",
        )
    if subcommand == "export":
        writes_file = "--output-file" in rest or re.search(r"\s-o[\s=]", rest) or STDOUT_TO_FILE.search(masked_rest)
        if not (writes_file or captured):
            refuse(
                "`infisical export` to stdout or a pipe prints every value.",
                f"For names, run: {SECRET_NAMES_COMMAND}\n"
                "To run a program with the secrets, use `infisical run -- <program>`.\n"
                "For a file, pass --output-file.",
            )
    if subcommand == "get":
        if not (captured or is_piped(masked_rest) or STDOUT_TO_FILE.search(masked_rest)):
            refuse(
                "`infisical secrets get` prints the value into your output.",
                f"To check a key exists, run: {SECRET_NAMES_COMMAND}\n"
                "To use the value, capture it (X=$(infisical secrets get KEY --plain --silent ...)) "
                "or pipe it into the command that needs it.",
            )
    if subcommand == "set" and "--show-values" in rest:
        refuse("`--show-values` prints the values you just set.", "Drop the flag.")
    if subcommand == "run" and not captured:
        check_infisical_run(rest)


def check_env_dump(masked_rest, captured):
    if captured or NAMES_ONLY_PIPE.match(masked_rest) or STDOUT_TO_FILE.match(masked_rest.lstrip()):
        return
    refuse(
        "a bare `env`, `printenv` or `set` prints every variable, and this shell may hold secrets.",
        "For names only: env | cut -d= -f1\nFor one variable: [ -n \"${NAME:-}\" ] && echo set",
    )


def shell_words(text):
    try:
        return shlex.split(text)
    except ValueError:
        return text.split()


def check_env_file_read(reader, rest, masked_rest, captured):
    arguments, pipe, after_pipe = masked_rest.partition("|")
    words = [word.rstrip(")") for word in shell_words(rest[: len(arguments)])]
    if reader in {"grep", "rg"} and not any(word in {"-e", "-f"} for word in words):
        search_pattern = next((word for word in words if not word.startswith("-")), None)
        if search_pattern in words:
            words.remove(search_pattern)
    names_a_secret_file = any(ENV_FILE.fullmatch(word) for word in words)
    if not names_a_secret_file or captured or STDOUT_TO_FILE.search(masked_rest):
        return
    if NAMES_ONLY_PIPE.match(pipe + after_pipe):
        return
    if reader in {"grep", "rg"} and PRINTS_NO_MATCHED_LINE.search(arguments):
        return
    refuse(
        "this prints the values in a .env file.",
        "For names: cut -d= -f1 .env\nTo check one key is set: grep -q '^KEY=' .env && echo set\n"
        "To use a value, capture it: X=$(grep '^KEY=' .env | cut -d= -f2-)",
    )


def check_printed_capture(statement):
    for capture in UNPIPED_CAPTURE.finditer(statement):
        outside = statement[: capture.start()] + statement[capture.end() :]
        goes_elsewhere = is_piped(outside) or STDOUT_TO_FILE.search(outside)
        if subcommand_of(capture.group(1)) in VALUE_SUBCOMMANDS and not goes_elsewhere:
            refuse(
                "this echoes a captured secret into your output.",
                f"To check a key exists, run: {SECRET_NAMES_COMMAND}\n"
                "To check a value, reduce it inside the capture: $(infisical secrets get KEY --plain --silent ... | wc -c)",
            )


def main():
    command = (json.load(sys.stdin).get("tool_input") or {}).get("command") or ""
    command = LINE_CONTINUATION.sub(" ", HEREDOC.sub("", command))
    masked = mask(QUOTED, command)
    for statement in PRINT_STATEMENT.finditer(mask(SINGLE_QUOTED, command)):
        check_printed_capture(statement.group(1))
    for match in INFISICAL.finditer(masked):
        start, end = match.span(1)
        check_infisical(command[start:end], masked[start:end], is_captured(masked, start, masked[start:end]))
    for match in ENV_FILE_READ.finditer(masked):
        start, end = match.span(2)
        check_env_file_read(match.group(1), command[start:end], masked[start:end], is_captured(masked, start, masked[start:end]))
    for match in ENV_DUMP.finditer(masked):
        start, end = match.span(1)
        check_env_dump(masked[start:end], is_captured(masked, start, masked[start:end]))


main()
