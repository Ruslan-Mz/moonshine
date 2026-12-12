"""Tests for read-boundary.py: python3 -B -m unittest discover -s .claude/hooks -p 'test_*.py' (-B: no __pycache__ under .claude/; CLAUDE.md, Commands)"""

import importlib.util
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest

HOOK = os.path.join(os.path.dirname(os.path.realpath(__file__)), "read-boundary.py")
REPO = os.path.realpath(os.path.join(os.path.dirname(HOOK), "..", ".."))
# P-SP2: the shared literal vectors of the s/<id> rule, also read by scripts/matcher.test.mjs.
with open(os.path.join(REPO, "scripts", "guard", "scratch-id.vectors.json"), encoding="utf-8") as vectors_file:
    VECTORS = json.load(vectors_file)["vectors"]
OWN = next(v for v in VECTORS if v["session"].startswith("deadbeef"))
OTHER_S = next(v for v in VECTORS if v["session"].startswith("11111111"))
S_ROOT = f"/private/tmp/claude-{os.getuid()}/s"


def s_pad(vector, root=S_ROOT):
    return os.path.join(root, vector["id"], "scratchpad")
SLUG = re.sub(r"[^A-Za-z0-9]", "-", REPO)
PROJECT = os.path.join(os.path.expanduser("~/.claude/projects"), SLUG)
SESSION = "11111111-2222-3333-4444-555555555555"
OTHER = "99999999-8888-7777-6666-555555555555"
TMP_SESSION = f"/private/tmp/claude-{os.getuid()}/{SLUG}/{SESSION}"
# A Linux session's scratchpad root (a cloud session). On macOS /tmp is a link to /private/tmp.
LINUX_TMP = f"/tmp/claude-{os.getuid()}/{SLUG}"
LINUX_TMP_SESSION = f"{LINUX_TMP}/{SESSION}"


class ReadBoundaryTests(unittest.TestCase):
    def run_hook(self, payload):
        data = payload if isinstance(payload, str) else json.dumps(payload)
        return subprocess.run(
            ["/usr/bin/env", "python3", HOOK], input=data, capture_output=True, text=True,
            cwd=REPO, timeout=30)

    def call(self, tool, **tool_input):
        return self.run_hook({
            "session_id": SESSION, "cwd": REPO,
            "transcript_path": os.path.join(PROJECT, SESSION + ".jsonl"),
            "scratchpad_dir": os.path.join(TMP_SESSION, "scratchpad"),
            "tool_name": tool, "tool_input": tool_input,
        })

    def assertAllowed(self, result):
        self.assertEqual(result.returncode, 0, result.stderr)

    def assertDenied(self, result, reason="read-boundary:"):
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn(reason, result.stderr)

    # Allowed

    def test_files_in_the_repository_existing_or_not(self):
        self.assertAllowed(self.call("Read", file_path=os.path.join(REPO, "CLAUDE.md")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(REPO, "no/such/file.md")))
        self.assertAllowed(self.call("Read", file_path="docs/ROADMAP.md"))

    def test_this_sessions_folders_and_the_project_memory(self):
        self.assertAllowed(self.call("Read", file_path=os.path.join(TMP_SESSION, "scratchpad", "a.txt")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(TMP_SESSION, "tasks", "b.output")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(PROJECT, "memory", "MEMORY.md")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(PROJECT, SESSION, "tool-results", "x.txt")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(PROJECT, SESSION, "subagents", "a.jsonl")))
        self.assertAllowed(self.call("Read", file_path=os.path.join(PROJECT, SESSION + ".jsonl")))

    def test_grep_and_glob_with_a_folder_in_path_and_a_relative_pattern(self):
        self.assertAllowed(self.call("Grep", pattern="TODO"))
        self.assertAllowed(self.call("Grep", pattern="TODO", path="docs", glob="*.md"))
        self.assertAllowed(self.call("Grep", pattern="TODO", glob="*.{swift,md}"))
        self.assertAllowed(self.call("Glob", pattern="**/*.swift"))
        self.assertAllowed(self.call("Glob", pattern="docs/**/*.md", path=REPO))
        self.assertAllowed(self.call("Glob", pattern="{docs,design}/**/*.md"))
        self.assertAllowed(self.call("Glob", pattern="*.md", path=os.path.join(TMP_SESSION, "scratchpad")))

    def test_other_tools_are_not_checked(self):
        self.assertAllowed(self.call("Bash", command="ls ~"))

    # Denied: outside the boundary

    def test_home_folder_and_system_files(self):
        self.assertDenied(self.call("Read", file_path=os.path.expanduser("~/.CFUserTextEncoding")))
        self.assertDenied(self.call("Read", file_path="~/.zshrc"))
        self.assertDenied(self.call("Read", file_path="/etc/hosts"))

    def test_other_sessions_and_other_projects(self):
        self.assertDenied(self.call("Read", file_path=os.path.join(PROJECT, OTHER + ".jsonl")))
        self.assertDenied(self.call("Read", file_path=os.path.join(PROJECT, OTHER, "tool-results", "x.txt")))
        self.assertDenied(self.call("Grep", pattern="x", path=PROJECT))
        self.assertDenied(self.call("Read", file_path=os.path.join(PROJECT + "-other", "memory", "x.md")))
        tmp_other = f"/private/tmp/claude-{os.getuid()}/{SLUG}/{OTHER}/scratchpad/a.txt"
        self.assertDenied(self.call("Read", file_path=tmp_other))
        self.assertDenied(self.call("Read", file_path=f"/private/tmp/claude-{os.getuid()}/other/a.txt"))
        self.assertDenied(self.call("Read", file_path=os.path.join(os.environ.get("TMPDIR", "/tmp"), "a.txt")))

    def test_dot_dot_out_of_the_repository(self):
        self.assertDenied(self.call("Read", file_path=os.path.join(REPO, "..", "x.md")))
        self.assertDenied(self.call("Read", file_path="../../x.md"))

    def test_a_symlink_inside_an_allowed_folder_pointing_out(self):
        # A temporary folder inside the repository (an allowed root), so it runs in CI too.
        scratch = tempfile.mkdtemp(dir=REPO, prefix=".read-boundary-test-")
        try:
            os.symlink("/etc", os.path.join(scratch, "link"))
            self.assertDenied(self.call("Read", file_path=os.path.join(scratch, "link", "hosts")))
            self.assertDenied(self.call("Grep", pattern="x", path=os.path.join(scratch, "link")))
        finally:
            os.unlink(os.path.join(scratch, "link"))
            os.rmdir(scratch)

    # The Linux temp root: the same shape and the same rule as the macOS one

    def test_the_linux_temp_root_of_this_session(self):
        self.assertAllowed(self.call("Read", file_path=os.path.join(LINUX_TMP_SESSION, "scratchpad", "a.txt")))
        self.assertAllowed(self.call("Glob", pattern="*.md", path=os.path.join(LINUX_TMP_SESSION, "scratchpad")))

    def test_another_sessions_linux_temp_folder(self):
        self.assertDenied(self.call("Read", file_path=os.path.join(LINUX_TMP, OTHER, "scratchpad", "a.txt")))
        self.assertDenied(self.call("Grep", pattern="x", path=LINUX_TMP))
        self.assertDenied(self.call("Read", file_path=f"/tmp/claude-{os.getuid()}/other/a.txt"))

    def test_dot_dot_out_of_the_linux_temp_session(self):
        escape = os.path.join(LINUX_TMP_SESSION, "..", OTHER, "scratchpad", "a.txt")
        self.assertDenied(self.call("Read", file_path=escape))
        self.assertDenied(self.call("Read", file_path=os.path.join(LINUX_TMP_SESSION, "scratchpad", "..", "..", "x")))

    def test_a_symlink_in_the_linux_temp_session_pointing_out(self):
        created = not os.path.exists(LINUX_TMP_SESSION)
        os.makedirs(LINUX_TMP_SESSION, exist_ok=True)
        scratch = tempfile.mkdtemp(dir=LINUX_TMP_SESSION, prefix="read-boundary-test-")
        try:
            os.symlink("/etc", os.path.join(scratch, "link"))
            self.assertDenied(self.call("Read", file_path=os.path.join(scratch, "link", "hosts")))
            self.assertDenied(self.call("Grep", pattern="x", path=os.path.join(scratch, "link")))
        finally:
            os.unlink(os.path.join(scratch, "link"))
            os.rmdir(scratch)
            if created:
                os.rmdir(LINUX_TMP_SESSION)

    def test_grep_path_outside(self):
        self.assertDenied(self.call("Grep", pattern="x", path="~"))
        self.assertDenied(self.call("Glob", pattern="*.md", path="/"))

    # Denied: every bypass from the PR #11 review, and their neighbours

    def test_absolute_or_home_patterns_in_any_spelling(self):
        for pattern in ["/**/*.md", "/U*/x/**/*.md", "/[V]olumes/**", "/{Users,Volumes}/**", "/etc",
                        "/etc/*", "/Volumes/**/*.md", "{/etc,/Users}/**", "{docs,/etc}/*", "~/**/*.md",
                        "~", "{~,docs}/*"]:
            with self.subTest(pattern=pattern):
                self.assertDenied(self.call("Glob", pattern=pattern))
                self.assertDenied(self.call("Grep", pattern="x", glob=pattern))

    def test_dot_dot_in_any_spelling(self):
        for pattern in ["../../**/*.md", "docs/**/../../../x", "{..,x}/{..,y}/*", "{docs,..}/*",
                        "[.][.]/*", ".[.]/*", "[.]./*", "??/*", "docs/[.][.]/x", "[^x][^x]/*",
                        "[!x][!x]/*", "[,-0][,-0]/*", "*./*", "[].][.]/*", "..*/x", "[.]*/x"]:
            with self.subTest(pattern=pattern):
                self.assertDenied(self.call("Glob", pattern=pattern))
                self.assertDenied(self.call("Grep", pattern="x", glob=pattern))

    def test_the_denial_says_how_to_search_instead(self):
        result = self.call("Glob", pattern="/etc/*")
        self.assertIn("pass the folder in `path` and a relative pattern", result.stderr)

    # Not denied by name: the hook has one job, nothing outside the allowed roots (owner,
    # PR #11 round 2). Real data is kept out by CLAUDE.md rule 5 and .gitignore until S4.

    def test_names_inside_the_repository_are_not_denied(self):
        self.assertAllowed(self.call("Read", file_path=os.path.join(REPO, "data", "x.txt")))
        self.assertAllowed(self.call("Glob", pattern="data/*"))
        self.assertAllowed(self.call("Glob", pattern="*.md"))
        self.assertAllowed(self.call("Glob", pattern="[a-z]*/**/*.{swift,md}"))

    # Denied: input it cannot parse or check

    def test_input_it_cannot_parse_or_check(self):
        self.assertDenied(self.run_hook("not json"))
        self.assertDenied(self.run_hook(""))
        self.assertDenied(self.run_hook({"tool_name": "Read"}))
        self.assertDenied(self.run_hook({"tool_name": "Read", "tool_input": {}}))
        self.assertDenied(self.call("Read", file_path=""), "Read without a file_path")
        self.assertDenied(self.call("Read"), "could not check the call")
        self.assertDenied(self.run_hook({"tool_name": "Read", "session_id": SESSION, "cwd": REPO,
                                         "tool_input": {"file_path": 3}}))
        self.assertDenied(self.run_hook({"tool_name": "Read", "cwd": REPO,
                                         "tool_input": {"file_path": "CLAUDE.md"}}))
        self.assertDenied(self.run_hook({"tool_name": "Read", "session_id": "../x", "cwd": REPO,
                                         "tool_input": {"file_path": "CLAUDE.md"}}))
        self.assertDenied(self.run_hook({"tool_name": "Grep", "session_id": SESSION, "tool_input": "x"}))
        self.assertDenied(self.call("Glob", pattern=["*"]))
        self.assertDenied(self.call("Glob", pattern="{a,b"))
        self.assertDenied(self.call("Glob", pattern="a\\/b"))
        self.assertDenied(self.call("Glob", pattern="{" * 12 + "a,b" + "}" * 12 + "{a,b}" * 12))

    # P-SP2 (owner, 2026-12-12): the session's own s/<id> scratchpad, through scratchpad_dir. A
    # scratchpad_dir that is absent, of another shape or disagrees with session_id adds no root and
    # never denies the whole call.

    def s_call(self, tool, session=OWN["session"], scratchpad=None, **tool_input):
        event = {"session_id": session, "cwd": REPO, "tool_name": tool, "tool_input": tool_input}
        if scratchpad is not False:
            event["scratchpad_dir"] = s_pad(OWN) if scratchpad is None else scratchpad
        return self.run_hook(event)

    def test_scratch_id_gives_every_shared_vector_its_id(self):
        spec = importlib.util.spec_from_file_location("read_boundary", HOOK)
        hook = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(hook)
        self.assertGreaterEqual(len(VECTORS), 4)
        for vector in VECTORS:
            self.assertEqual(hook.scratch_id(vector["session"]), vector["id"], vector["session"])
        for session in [None, 7, "", "session-1", OWN["session"].upper(), OWN["session"] + "\n",
                        OWN["session"][:-1], "0000000g-0000-4000-8000-000000000001"]:
            self.assertIsNone(hook.scratch_id(session), repr(session))

    def test_the_own_s_scratchpad(self):
        self.assertAllowed(self.s_call("Read", file_path=os.path.join(s_pad(OWN), "a.txt")))
        self.assertAllowed(self.s_call("Read", file_path=os.path.join(s_pad(OWN), "review", "pr-7", "x.swift")))
        self.assertAllowed(self.s_call("Glob", pattern="*.md", path=s_pad(OWN)))

    def test_the_linux_s_scratchpad(self):
        linux = f"/tmp/claude-{os.getuid()}/s"
        self.assertAllowed(self.s_call("Read", scratchpad=s_pad(OWN, linux), file_path=os.path.join(s_pad(OWN, linux), "a.txt")))

    def test_another_sessions_s_scratchpad(self):
        self.assertDenied(self.s_call("Read", file_path=os.path.join(s_pad(OTHER_S), "a.txt")))
        # A scratchpad_dir naming another session's folder is not tied to this session_id.
        self.assertDenied(self.s_call("Read", scratchpad=s_pad(OTHER_S), file_path=os.path.join(s_pad(OTHER_S), "a.txt")))
        self.assertDenied(self.s_call("Grep", pattern="x", path=S_ROOT))
        self.assertDenied(self.s_call("Read", file_path=os.path.join(S_ROOT, OWN["id"], "a.txt")))

    def test_dot_dot_out_of_the_own_s_scratchpad(self):
        escape = os.path.join(s_pad(OWN), "..", "..", OTHER_S["id"], "scratchpad", "a.txt")
        self.assertDenied(self.s_call("Read", file_path=escape))

    def test_a_scratchpad_dir_that_ties_to_no_session_adds_no_root_and_denies_nothing_else(self):
        cases = {
            "absent": {"scratchpad": False},
            "another session's": {"scratchpad": s_pad(OTHER_S)},
            "an upper-case session": {"session": OWN["session"].upper()},
            "a session id that is no UUID": {"session": SESSION.replace("-", "")},
            "the s/<id> folder itself": {"scratchpad": os.path.join(S_ROOT, OWN["id"])},
            "under another base": {"scratchpad": s_pad(OWN, "/var/tmp/claude/s")},
            "a relative path": {"scratchpad": os.path.join("s", OWN["id"], "scratchpad")},
            "not a string": {"scratchpad": 7},
            "the project shape": {"scratchpad": os.path.join(TMP_SESSION, "scratchpad")},
        }
        for name, case in cases.items():
            with self.subTest(case=name):
                self.assertDenied(self.s_call("Read", file_path=os.path.join(s_pad(OWN), "a.txt"), **case))
                self.assertAllowed(self.s_call("Read", file_path=os.path.join(REPO, "CLAUDE.md"), **case))

    def test_an_s_scratchpad_that_is_a_link_adds_no_root(self):
        # Under the real temp root (on macOS /tmp leads to /private/tmp), so the link is where Claude
        # Code's folder would be and its target is another session's. Session ids new for each run
        # (pid plus random; PR #96 round 1): no run shares or skips a fixture, and each removes its own.
        spec = importlib.util.spec_from_file_location("read_boundary", HOOK)
        hook = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(hook)
        root = f"/tmp/claude-{os.getuid()}/s"
        hexes = (f"{os.getpid() % 16**8:08x}{os.urandom(12).hex()}" for _ in range(2))
        session, other = (f"{h[:8]}-{h[8:12]}-{h[12:16]}-{h[16:20]}-{h[20:]}" for h in hexes)
        folder, target = os.path.join(root, hook.scratch_id(session)), os.path.join(root, hook.scratch_id(other))
        made = []
        try:
            for path in (folder, target):
                os.makedirs(path)  # fails, never skips, if the folder exists; removes only its own
                made.append(path)
            os.mkdir(os.path.join(target, "scratchpad"))
            pad = os.path.join(folder, "scratchpad")
            os.symlink(os.path.join(target, "scratchpad"), pad)
            self.assertDenied(self.s_call("Read", session=session, scratchpad=pad, file_path=os.path.join(pad, "a.txt")))
            self.assertAllowed(self.s_call("Read", session=session, scratchpad=pad, file_path=os.path.join(REPO, "CLAUDE.md")))
        finally:
            for path in made:
                shutil.rmtree(path, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
