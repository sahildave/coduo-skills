#!/usr/bin/env python3
"""Tests for coduo-testflight's testflight-cloud, against a fake asc and a throwaway git repository."""

import json
import os
import subprocess
import tempfile
import unittest
from datetime import datetime, timedelta, timezone

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT = os.path.join(ROOT, "plugins/coduo/skills/coduo-testflight/scripts/testflight-cloud")
FAKE = """#!/usr/bin/env python3
import json, os, sys
here = os.path.dirname(os.path.abspath(__file__))
args = sys.argv[1:sys.argv.index("--output")]
with open(here + "/calls", "a") as f:
    f.write(" ".join(args) + "\\n")
answers = json.load(open(here + "/answers.json"))
for key in sorted(answers, key=len, reverse=True):
    if " ".join(args).startswith(key):
        value = answers[key]
        if isinstance(value, dict) and "sequence" in value:
            count = sum(line.startswith(key) for line in open(here + "/calls"))
            value = value["sequence"][min(count, len(value["sequence"])) - 1]
        if isinstance(value, dict) and "push" in value:
            os.system("cd " + here + "/repo && git -c user.name=t -c user.email=t@e.c -c commit.gpgsign=false"
                      " commit -q --allow-empty -m moved && git push -q origin main")
            value = value["push"]
        if isinstance(value, dict) and "error" in value:
            sys.exit(value["error"])
        if value == "fail":
            sys.exit("Error: refused")
        print(json.dumps(value))
        sys.exit()
sys.exit("no answer for " + " ".join(args))
"""


def stamp(ago):
    return (datetime.now(timezone.utc) - ago).strftime("%Y-%m-%dT%H:%M:%S.123Z")


def rows(*items):
    return {"data": list(items)}


class TestflightCloud(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.temp = temp.name
        self.fake = os.path.join(self.temp, "asc")
        with open(self.fake, "w") as f:
            f.write(FAKE)
        os.chmod(self.fake, 0o755)
        self.repo = os.path.join(self.temp, "repo")
        origin = os.path.join(self.temp, "coduo-studio", "games.git")
        self.git("init", "-q", "--bare", "-b", "main", origin, cwd=self.temp)
        self.git("init", "-q", "-b", "main", self.repo, cwd=self.temp)
        self.git("remote", "add", "origin", origin)
        os.mkdir(os.path.join(self.repo, "game"))
        self.write("game/stores.env", "ASC_APP_ID=11\n")
        self.write("game/pubspec.yaml", "name: game\nversion: 1.0.0+18\n")
        self.sha = self.push()
        self.workflow = {"name": "TestFlight", "isEnabled": True, "manualBranchStartCondition": {},
                         "actions": [{"actionType": "ARCHIVE", "platform": "IOS", "buildDistributionAudience": None}]}
        self.answers = {
            "apps view": {"data": {"attributes": {"name": "Game"}}},
            "builds list": rows(),
            "xcode-cloud products list": rows({"id": "P"}),
            "xcode-cloud products workflows": rows({"id": "W", "attributes": self.workflow}),
            "xcode-cloud products primary-repositories": rows(
                {"attributes": {"ownerName": "Coduo-Studio", "repositoryName": "games"}}),
            "xcode-cloud products build-runs": rows(),
            "testflight groups list": rows(
                {"id": "G", "attributes": {"name": "Internal", "isInternalGroup": True, "hasAccessToAllBuilds": True}}),
            "testflight testers list": rows({"id": "a"}, {"id": "b"}),
            "testflight distribution view": rows({"attributes": {"internalBuildState": "IN_BETA_TESTING"}}),
            "xcode-cloud run": {"buildRunId": "R"},
            "xcode-cloud status": self.status(self.sha),
            "xcode-cloud doctor": {"conclusion": "The export failed.", "actions": [{"issues": [
                {"issueType": "WARNING", "message": "old linker flag"},
                {"issueType": "ERROR", "message": "signing failed"}]}]},
        }

    def status(self, sha, result="SUCCEEDED"):
        return {"executionProgress": "COMPLETE", "completionStatus": result, "sourceCommit": {"commitSha": sha}}

    def git(self, *args, cwd=None):
        return subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.com", "-c",
                               "commit.gpgsign=false", *args], cwd=cwd or self.repo, check=True,
                              capture_output=True, text=True).stdout.strip()

    def write(self, name, text):
        with open(os.path.join(self.repo, name), "w") as f:
            f.write(text)

    def push(self):
        self.git("add", "-A")
        self.git("commit", "-qm", "change")
        self.git("push", "-q", "origin", "main")
        return self.git("rev-parse", "HEAD")

    def call(self, *args):
        with open(os.path.join(self.temp, "answers.json"), "w") as f:
            json.dump(self.answers, f)
        open(os.path.join(self.temp, "calls"), "w").close()
        env = {**os.environ, "ASC": self.fake, "PATH": self.temp + os.pathsep + os.environ["PATH"],
               "TESTFLIGHT_CLOUD_POLL": "0"}
        p = subprocess.run([SCRIPT, *args], cwd=self.repo, env=env, capture_output=True, text=True, timeout=30)
        with open(os.path.join(self.temp, "calls")) as f:
            self.starts = sum(line.startswith("xcode-cloud run") for line in f)
        return p.returncode, p.stdout + p.stderr

    def refuses(self, text, *args):
        code, out = self.call(*(args or ("plan", "game")))
        self.assertEqual(code, 1, out)
        self.assertIn(text, out)
        self.assertEqual(self.starts, 0)

    @property
    def token(self):
        return f"11:1.0.0+18:{self.sha[:12]}"

    def test_plan_prints_the_start_command_and_starts_nothing(self):
        code, out = self.call("plan", "game")
        self.assertEqual(code, 0, out)
        self.assertIn(f"start {self.repo}/game --confirm {self.token}", out)
        self.assertIn("testers   2", out)
        self.assertEqual(self.starts, 0)

    def test_start_runs_once_and_waits_for_testers(self):
        done = rows({"id": "B", "attributes": {"processingState": "VALID"}})
        self.answers["builds list"] = {"sequence": [rows(), rows(), done]}
        code, out = self.call("start", "game", "--confirm", self.token)
        self.assertEqual(code, 0, out)
        self.assertIn("build id B", out)
        self.assertEqual(self.starts, 1)

    def test_start_refuses_a_missing_or_old_token(self):
        self.refuses("needs --confirm", "start", "game")
        old = self.token
        self.write("game/new.txt", "x")
        self.push()
        self.refuses("the plan is now", "start", "game", "--confirm", old)

    def test_a_start_without_a_run_id_is_never_tried_again(self):
        for answer in ("fail", {"unexpected": 1}):
            self.answers["xcode-cloud run"] = answer
            code, out = self.call("start", "game", "--confirm", self.token)
            self.assertEqual(code, 1)
            self.assertIn("Do not start again", out)
            self.assertEqual(self.starts, 1)

    def test_start_reports_another_commit_or_a_failed_run(self):
        self.answers["xcode-cloud status"] = self.status("f" * 40)
        self.assertIn("not the approved", self.call("start", "game", "--confirm", self.token)[1])
        self.answers["xcode-cloud status"] = self.status(self.sha, "FAILED")
        code, out = self.call("start", "game", "--confirm", self.token)
        self.assertEqual(code, 1)
        self.assertIn("ended FAILED", out)
        self.assertIn("signing failed", out)
        self.assertNotIn("old linker flag", out)
        self.answers["xcode-cloud doctor"] = "fail"
        self.assertIn("ended FAILED", self.call("start", "game", "--confirm", self.token)[1])

    def test_a_mismatched_commit_is_reported_while_the_build_still_runs(self):
        running = {"executionProgress": "RUNNING", "completionStatus": "", "sourceCommit": {"commitSha": "f" * 40}}
        self.answers["xcode-cloud status"] = {"sequence": [running]}
        self.assertIn("unless someone cancels run R", self.call("start", "game", "--confirm", self.token)[1])

    def test_start_refuses_when_the_branch_moves_during_the_checks(self):
        self.answers["testflight testers list"] = {"push": rows({"id": "a"})}
        self.refuses("moved during the checks", "start", "game", "--confirm", self.token)

    def test_start_says_when_xcode_cloud_does_not_know_the_branch(self):
        self.answers["xcode-cloud run"] = {"error": "no git reference named \"main\" found"}
        self.assertIn("nothing started", self.call("start", "game", "--confirm", self.token)[1])

    def test_plan_refuses_a_commit_that_is_already_built(self):
        self.answers["xcode-cloud products build-runs"] = rows({"id": "R9", "attributes": {
            "executionProgress": "COMPLETE", "completionStatus": "SUCCEEDED", "createdDate": stamp(timedelta(minutes=9)),
            "sourceCommit": {"commitSha": self.sha}}})
        self.refuses("already built")

    def test_plan_refuses_hooks_that_number_the_build_from_a_tag(self):
        self.write("game/notes.md", "CI_TAG")
        self.push()
        self.assertEqual(self.call("plan", "game")[0], 0)
        self.write("game/xcode-cloud", "from-tag $CI_TAG")
        self.push()
        self.refuses("from a tag")

    def test_plan_refuses_a_group_without_testers(self):
        self.answers["testflight testers list"] = rows()
        self.refuses("no testers")

    def test_plan_reads_the_pushed_version(self):
        self.write("game/pubspec.yaml", "version: 1.0.0+19\n")
        self.assertIn("1.0.0+18", self.call("plan", "game")[1])
        self.refuses("pubspec.yaml", "plan", "game", "--version", "1.0.0+19")

    def test_plan_needs_a_version_without_a_pubspec(self):
        self.git("rm", "-q", "game/pubspec.yaml")
        self.push()
        self.refuses("pass --version")
        code, out = self.call("plan", "game", "--version", "2.0+3")
        self.assertEqual(code, 0, out)
        self.assertIn("not read from the repository", out)

    def test_plan_refuses_a_build_already_on_testflight(self):
        self.answers["builds list"] = rows({"id": "B"})
        self.refuses("already has")

    def test_plan_refuses_the_wrong_workflow(self):
        for change, text in (({"name": "Other"}, "no Xcode Cloud workflow"), ({"isEnabled": False}, "turned off"),
                             ({"manualBranchStartCondition": None}, "manual start"), ({"actions": []}, "one action")):
            before = dict(self.workflow)
            self.workflow.update(change)
            self.refuses(text)
            self.workflow.update(before)
        self.workflow["actions"][0]["buildDistributionAudience"] = "INTERNAL_ONLY"
        self.refuses("renumber")

    def test_plan_refuses_another_repository(self):
        self.answers["xcode-cloud products primary-repositories"]["data"][0]["attributes"]["repositoryName"] = "old"
        self.refuses("builds this app from Coduo-Studio/old")

    def test_plan_refuses_a_running_build_but_not_a_stuck_old_one(self):
        run = {"executionProgress": "RUNNING", "createdDate": stamp(timedelta(minutes=5)), "startedDate": None}
        self.answers["xcode-cloud products build-runs"] = rows({"id": "R9", "attributes": run})
        self.refuses("--run-id R9")
        run["createdDate"] = stamp(timedelta(days=8))
        self.assertEqual(self.call("plan", "game")[0], 0)

    def test_plan_refuses_past_the_free_minutes(self):
        now = datetime.now(timezone.utc)
        run = {"executionProgress": "COMPLETE", "createdDate": stamp(timedelta()), "startedDate": stamp(timedelta()),
               "finishedDate": (now + timedelta(minutes=1381)).strftime("%Y-%m-%dT%H:%M:%SZ")}
        self.answers["xcode-cloud products build-runs"] = rows({"id": "R", "attributes": run})
        self.refuses("free Xcode Cloud minutes")

    def test_plan_refuses_without_the_internal_group(self):
        self.answers["testflight groups list"] = rows()
        self.refuses("no internal group")

    def test_wait_reads_the_version_from_the_built_commit(self):
        self.answers["builds list"] = rows({"id": "B", "attributes": {"processingState": "VALID"}})
        code, out = self.call("wait", "game", "--run-id", "R")
        self.assertEqual(code, 0, out)
        self.assertIn("1.0.0+18 is on TestFlight", out)

    def test_wait_reports_missing_compliance(self):
        self.answers["builds list"] = rows({"id": "B", "attributes": {"processingState": "VALID"}})
        self.answers["testflight distribution view"] = rows(
            {"attributes": {"internalBuildState": "MISSING_EXPORT_COMPLIANCE"}})
        self.refuses("encryption answer", "wait", "game", "--run-id", "R")


if __name__ == "__main__":
    unittest.main()
