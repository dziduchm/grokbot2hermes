"""Tests for hermes-kit/v1.0.0/check-g2c-run-alerts-v1.0.0.sh.

Each test drives the real check script in a throwaway fixture tree (a temp
git repo holding stub files that carry exactly the marker strings the static
mode greps for), so nothing touches a real Hermes install. The tree pin is
satisfied through the script's G2C_EXPECTED_TREE override (documented as
fake-tree-test-only); the runtime mode drives G2C_PRE_RESTART_LINES and a
fake $HOME agent log. The script must also WRITE NOTHING: one test snapshot
hashes the fixture tree and $HOME before/after a run (the .git dir is
excluded from the snapshot because `git status` legitimately refreshes its
own index, and the script never touches it).

The module is unittest-compatible on purpose: the repo's CI runs the stdlib
unittest suite. pytest runs it fine too (no pytest-only features used).
"""

import hashlib
import os
import shutil
import subprocess
import sys
import tempfile
import unittest

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRIPT_PATH = os.path.join(
    REPO_ROOT, "hermes-kit", "v1.0.0", "check-g2c-run-alerts-v1.0.0.sh"
)

FILLER_LINE = "filler log line"
LEDGER_REL = ("", ".g2c", "alerts.jsonl")
DEFAULT_PROFILES = "alpha,beta,gamma"
DEFAULT_INTERVAL = "30.0"

# The password-login stubs: same def order in both variants; only the CALL
# order inside the auth_password_login route body differs, which is exactly
# what the route-body ordering check must read (region 7). Def-order swaps
# must NOT fool either the passing or the failing variant.
ROUTES_GOOD = (
    "# stub\n"
    "_pw_account_refusals = {}\n"
    "def _password_account_saturated(username) -> bool:\n"
    "    return False\n"
    "def _password_refuse_account(username) -> None:\n"
    "    _pw_account_refusals[username] = 1\n"
    "def _password_rate_limited(ip) -> bool:\n"
    "    return False\n"
    "async def _refuse_private_launch_browser_login(request, allow_native=True) -> None:\n"
    "    return None\n"
    "async def auth_password_login(request, body):\n"
    "    _refuse_private_launch_browser_login(request, allow_native=True)\n"
    "    ip_limited = _password_rate_limited(getattr(body, 'ip', ''))\n"
    "    if ip_limited and _password_account_saturated(body.username):\n"
    "        _password_refuse_account(body.username)\n"
)
ROUTES_BAD_CALL_ORDER = (
    "# broken stub: same def order as the good stub, but the route body\n"
    "# calls the G2C account limiter BEFORE the launch-browser refusal;\n"
    "# the route-body ordering check must refuse exactly this (region 7).\n"
    "_pw_account_refusals = {}\n"
    "def _password_account_saturated(username) -> bool:\n"
    "    return False\n"
    "def _password_refuse_account(username) -> None:\n"
    "    _pw_account_refusals[username] = 1\n"
    "def _password_rate_limited(ip) -> bool:\n"
    "    return False\n"
    "async def _refuse_private_launch_browser_login(request, allow_native=True) -> None:\n"
    "    return None\n"
    "async def auth_password_login(request, body):\n"
    "    ip_limited = _password_rate_limited(getattr(body, 'ip', ''))\n"
    "    if ip_limited and _password_account_saturated(body.username):\n"
    "        _password_refuse_account(body.username)\n"
    "    _refuse_private_launch_browser_login(request, allow_native=True)\n"
)

TREE_FILES = {
    "hermes_cli/web_routers/run_alerts_emitter.py": (
        "# stub\nSUPPRESS_KEY_SUFFIX = 'k'\nsuppressed_seen = set()\n"
        '_log.info("run-alerts emitter started: profiles=%s interval=%ss ledger=%s", ...)\n'
    ),
    "hermes_cli/web_routers/webapp_run_approvals.py": (
        "# stub\n_SERVED_KINDS = ()\ntimeout_s = 1\nCARD_PREFIX = 'card-'\n"
        "store = authority_store(authority)\nrows = store.admissions.match(principal_id='api')\n"
        "digest = body.get('action_digest')\n"
    ),
    "hermes_cli/dashboard_auth/login_page.py": (
        "# stub\nSCRIPT = 'hermes.deepLinkHash'\n"
    ),
    "hermes_cli/dashboard_auth/routes.py": ROUTES_GOOD,
    "hermes_cli/gateway_launchd.py": (
        "# stub\ndef _set_private_plist_mode():\n    return None\n"
    ),
    "hermes_cli/web_server.py": (
        "# stub\n"
        "from hermes_cli.web_routers import (\n"
        "    other_router,\n"
        "    webapp_run_approvals as _webapp_run_approvals_routes,\n"
        ")\n"
        "app.include_router(_webapp_run_approvals_routes.router)\n"
    ),
    "hermes_cli/web_server_app.py": (
        "# stub\nalerts_task = run_alerts_emitter.start_once(app)\n"
    ),
    "gateway/session_pending_controls.py": (
        "# stub\nrefusal = AuthorityRefusal('action_mismatch')\n"
        "too_long = not expected_digest.isascii()\n"
    ),
    "gateway/platforms/api_server_authority_runs.py": (
        "# stub\nexpected_digest = body.get('action_digest')\n"
    ),
    "tests/hermes_cli/test_run_alerts_emitter.py": "# stub test\n",
    "tests/hermes_cli/test_dashboard_auth_password_login.py": "# stub test\n",
}


def agent_log_line(profiles, interval, ledger):
    return (
        "run-alerts emitter started: profiles=%s interval=%ss ledger=%s"
        % (profiles, interval, ledger)
    )


def snapshot_hashes(root):
    """Content hashes of every file under root, path-relative to it."""
    hashes = {}
    for base, _dirnames, filenames in os.walk(root):
        for name in filenames:
            path = os.path.join(base, name)
            rel = os.path.relpath(path, root)
            with open(path, "rb") as handle:
                hashes[rel] = hashlib.sha1(handle.read()).hexdigest()
    return hashes


@unittest.skipUnless(shutil.which("bash"), "bash shell not on PATH")
@unittest.skipIf(sys.platform == "win32", "POSIX script; Windows parity is documented, not tested here")
class CheckScriptTestCase(unittest.TestCase):
    """Drives the real v1.0.0 check script against throwaway fixtures."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory(prefix="g2c-check-")
        self.home = self._tmp.name
        self.root = os.path.join(self.home, "tree")
        os.makedirs(self.root)
        for rel, content in TREE_FILES.items():
            self._write(rel, content)
        self._git(["init", "-q", "."])
        for rel in TREE_FILES:
            self._git(["add", rel])
        self._git(["-c", "user.name=fixture", "-c", "user.email=fixture@local",
                   "-c", "commit.gpgsign=false", "commit", "-q", "-m", "fixture"])
        out = subprocess.run(
            ["git", "-C", self.root, "rev-parse", "HEAD^{tree}"],
            check=True, capture_output=True, text=True, env=self._env(),
        )
        self.tree = out.stdout.strip()

    def tearDown(self):
        self._tmp.cleanup()

    def _write(self, rel, content):
        path = os.path.join(self.root, *rel.split("/"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8") as handle:
            handle.write(content)

    def _env(self):
        env = os.environ.copy()
        env["HOME"] = self.home
        return env

    def _git(self, args):
        """Runs a git subcommand in the fixture tree; init/commit are the only
        state changes, and they always happen BEFORE the script under test."""
        cmd = ["git", "-C", self.root] + (args if args[0] != "init" else ["init", "-q", self.root])
        subprocess.run(cmd, check=True, env=self._env(),
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def run_script(self, args, extra_env=None, root=None):
        env = self._env()
        env["G2C_EXPECTED_TREE"] = self.tree
        if extra_env:
            env.update(extra_env)
        return subprocess.run(
            ["bash", SCRIPT_PATH, root or self.root] + list(args),
            capture_output=True, text=True, timeout=120, env=env,
        )

    def default_ledger(self):
        return os.path.join(self.home, *LEDGER_REL)

    def write_agent_log(self, content=None, profiles=DEFAULT_PROFILES,
                        interval=DEFAULT_INTERVAL, ledger=None):
        """Writes 5 filler lines then the (default or given content) tail."""
        ledger = ledger or self.default_ledger()
        log_dir = os.path.join(self.home, ".hermes", "logs")
        os.makedirs(log_dir, exist_ok=True)
        path = os.path.join(log_dir, "agent.log")
        with open(path, "w", encoding="utf-8") as handle:
            for _ in range(5):
                handle.write(FILLER_LINE + "\n")
            if content is None:
                handle.write(agent_log_line(profiles, interval, ledger) + "\n")
            else:
                handle.write(content)
        return path

    # --- static mode ------------------------------------------------------

    def test_static_pass_on_fake_tree(self):
        result = self.run_script([])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: PASS", result.stdout)
        self.assertNotIn("MISSING:", result.stdout)
        self.assertIn("calls the launch-browser refusal", result.stdout)

    def test_static_fail_on_missing_marker(self):
        self._write(
            "hermes_cli/web_server.py",
            "# stub\napp.include_router(_other_router.router)\n",
        )
        result = self.run_script([])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: web_server.py includes", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)

    def test_static_fail_on_wrong_route_body_order(self):
        # Def order is IDENTICAL between the good and broken stubs; only the
        # call order inside auth_password_login flips. If the check still
        # compared def-statement line numbers it would pass here.
        self._write(
            "hermes_cli/dashboard_auth/routes.py",
            ROUTES_BAD_CALL_ORDER,
        )
        result = self.run_script([])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: routes.py auth_password_login ordering", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)

    def test_static_fail_on_missing_route_body(self):
        self._write(
            "hermes_cli/dashboard_auth/routes.py",
            "# stub: markers present, but no auth_password_login route\n"
            "_pw_account_refusals = {}\n"
        )
        result = self.run_script([])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: routes.py does not define auth_password_login",
                      result.stdout)

    def test_tree_override_rejects_non_hex(self):
        result = self.run_script([], {"G2C_EXPECTED_TREE": "not-hex"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("40 lowercase hex", result.stdout)
        self.assertNotIn("CHECK-G2C-RUN-ALERTS-V1.0.0: PASS", result.stdout)

    def test_tree_override_rejects_wrong_length(self):
        result = self.run_script([], {"G2C_EXPECTED_TREE": "abc" * 13})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("40 lowercase hex", result.stdout)

    def test_tree_override_valid_but_mismatched_fails(self):
        # A well-formed 40-hex override that simply names a different tree
        # must FAIL the identity check (script lines 88-93), not be waved
        # through as "valid shape".
        other = "f" * 40
        self.assertNotEqual(other, self.tree)
        result = self.run_script([], {"G2C_EXPECTED_TREE": other})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: HEAD^{tree} != %s" % other, result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)

    def test_non_git_root_fails(self):
        plain = os.path.join(self.home, "not-a-repo")
        os.makedirs(plain, exist_ok=True)
        result = self.run_script([], root=plain)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: HEAD^{tree} !=", result.stdout)
        self.assertIn("got: git-error", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)

    def test_dirty_tracked_tree_fails(self):
        # The identity pin alone would pass: the editable install executes the
        # working tree, so a tracked change must fail closed (fix round 1).
        self._write("hermes_cli/web_server_app.py",
                    "# stub, drifted\nalerts_task = run_alerts_emitter.start_once(app)\n")
        result = self.run_script([])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("FAIL: tracked working-tree changes present", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)

    def test_script_writes_nothing(self):
        # Static mode is read-only: every file under the fixture tree
        # (outside .git, which `git status` may legitimately refresh) and
        # under the fake $HOME must be byte-identical before/after.
        def relevant(root):
            return {p: h for p, h in snapshot_hashes(root).items()
                    if not p.startswith(".git" + os.sep)}

        before_tree = relevant(self.root)
        before_home = snapshot_hashes(self.home)
        result = self.run_script([])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(relevant(self.root), before_tree, "tree changed")
        self.assertEqual(snapshot_hashes(self.home), before_home, "HOME changed")

    # --- runtime mode: fail-closed G2C_PRE_RESTART_LINES matrix -----------

    # Original " 5" / "5 " entries moved to the padded-count tests below:
    # blank padding (space and tab) is now trimmed before the validation,
    # by design; blank-only, interior-whitespace and blank-padded refusal
    # shapes are covered there too.
    BAD_PRE_VALUES = ["", "abc", "-1", "0", "00", "012", "08", "9" * 16,
                      "18446744073709551616", "1.5"]

    def test_runtime_matrix_fails_closed_without_scanning(self):
        self.write_agent_log()  # a log with the expected line: a whole-log
        # scan would wrongly pass, so any pass here proves the guard works.
        for bad in self.BAD_PRE_VALUES:
            with self.subTest(pre=bad):
                result = self.run_script(["--runtime"],
                                         {"G2C_PRE_RESTART_LINES": bad})
                self.assertNotEqual(
                    result.returncode, 0,
                    "bad value %r must fail (stdout=%r)" % (bad, result.stdout),
                )
                self.assertIn("NOT scanning the log (fail closed)", result.stdout)
                self.assertNotIn("OK: exact emitter line", result.stdout)

    def test_runtime_pass_on_line_after_pre(self):
        self.write_agent_log()
        result = self.run_script(["--runtime"], {"G2C_PRE_RESTART_LINES": "5"})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("OK: exact emitter line", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: PASS", result.stdout)

    def test_runtime_ignores_line_at_or_before_pre(self):
        line = agent_log_line(DEFAULT_PROFILES, DEFAULT_INTERVAL,
                              self.default_ledger()) + "\n"
        self.write_agent_log(content=line)  # the line is log line 6
        result = self.run_script(["--runtime"], {"G2C_PRE_RESTART_LINES": "6"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: exact emitter line", result.stdout)

    # --- runtime mode: blank-padded counts (macOS wc -l output) -----------

    PADDED_PRE_OK = ["     5", "5   ", "\t5", "5\t", " \t 5 \t ", " " * 12 + "5"]

    def test_runtime_padded_count_passes_and_scans_beyond_trimmed(self):
        # Blank-padded counts (spaces and tabs, both sides) must validate
        # and scan only the lines after the TRIMMED count (the fixture log
        # holds 5 filler lines plus the emitter line: count 5 starts the
        # scan AT the emitter line).
        self.write_agent_log()
        for padded in self.PADDED_PRE_OK:
            with self.subTest(pre=padded):
                result = self.run_script(["--runtime"],
                                         {"G2C_PRE_RESTART_LINES": padded})
                self.assertEqual(
                    result.returncode, 0,
                    "padded value %r must pass after trimming (stdout=%r)"
                    % (padded, result.stdout),
                )
                self.assertIn("OK: exact emitter line", result.stdout)
                self.assertIn("(lines beyond 5)", result.stdout)

    PADDED_PRE_BAD = ["68 52", "", "   ", "\t\t", " \t\t\t ", "  0", "  012",
                      " 1234567890123456 ", " 68 52 "]

    def test_runtime_padded_count_still_refuses_fail_closed(self):
        # Interior whitespace, blank-only values and blank-padded zero /
        # leading-zero / 16+ digit values must still refuse WITHOUT scanning
        # the log, and the FAIL line must report the ORIGINAL (untrimmed)
        # value.
        self.write_agent_log()
        for padded in self.PADDED_PRE_BAD:
            with self.subTest(pre=padded):
                result = self.run_script(["--runtime"],
                                         {"G2C_PRE_RESTART_LINES": padded})
                self.assertNotEqual(
                    result.returncode, 0,
                    "padded value %r must refuse (stdout=%r)"
                    % (padded, result.stdout),
                )
                self.assertIn("NOT scanning the log (fail closed)",
                              result.stdout)
                self.assertNotIn("OK: exact emitter line", result.stdout)
                expected_echo = ("got: <unset>" if padded == ""
                                 else "got: %s;" % padded)
                self.assertIn(expected_echo, result.stdout)

    def test_runtime_padded_count_ignores_line_at_or_before_pre(self):
        # The scan offset comes from the TRIMMED count: with the emitter
        # line sitting at log line 6, a blank-padded count of 6 must still
        # MISS it (the scan begins beyond line 6).
        line = agent_log_line(DEFAULT_PROFILES, DEFAULT_INTERVAL,
                              self.default_ledger()) + "\n"
        self.write_agent_log(content=line)  # the line is log line 6
        result = self.run_script(["--runtime"],
                                 {"G2C_PRE_RESTART_LINES": "    6 "})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("MISSING: exact emitter line", result.stdout)
        self.assertIn("(lines beyond 6)", result.stdout)

    def test_runtime_missing_log_fails(self):
        result = self.run_script(["--runtime"], {"G2C_PRE_RESTART_LINES": "5"})
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("not found", result.stdout)

    def test_runtime_env_line_override(self):
        profiles = "alpha-beta,gamma"
        interval = "15.0"
        ledger = os.path.join(self.home, ".g2c", "other", "alerts.jsonl")
        self.write_agent_log(profiles=profiles, interval=interval, ledger=ledger)
        env = {
            "G2C_PRE_RESTART_LINES": "5",
            "G2C_EXPECTED_PROFILES": profiles,
            "G2C_EXPECTED_INTERVAL_SECS": interval,
            "G2C_EXPECTED_LEDGER": ledger,
        }
        result = self.run_script(["--runtime"], env)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("OK: exact emitter line", result.stdout)
        self.assertIn("profiles=alpha-beta,gamma interval=15.0s", result.stdout)

    def test_misordered_flag_prints_usage(self):
        # Round-2 review, NIT-3: mis-typed or mis-ordered dash-prefixed
        # arguments must print usage and exit 2, not silently become the
        # repo-root.
        for bad_args in (["--runime"], ["--runtime-extra"], ["-p"]):
            with self.subTest(args=bad_args):
                result = self.run_script(list(bad_args))
                self.assertEqual(result.returncode, 2, result.stdout)
                self.assertIn("USAGE:", result.stdout)
                self.assertIn("unexpected option", result.stdout)
                self.assertNotIn("CHECK-G2C-RUN-ALERTS-V1.0.0: PASS", result.stdout)

    def test_extra_positional_prints_usage(self):
        # Round-2 review, NIT-3: a second positional token must not silently
        # override the repo-root either.
        result = self.run_script(["unexpected-root"])
        self.assertEqual(result.returncode, 2, result.stdout)
        self.assertIn("USAGE:", result.stdout)
        self.assertIn("unexpected second positional", result.stdout)
        self.assertNotIn("CHECK-G2C-RUN-ALERTS-V1.0.0: PASS", result.stdout)

    # --- round-2 review: NIT-1 bound at the next column-0 def -------------

    def test_route_body_search_bounded_at_next_def(self):
        # The limiter-shaped call sits in a LATER function (its own column-0
        # def) after the route body ends. With the NIT-1 bound the route-body
        # search stops at the next def, so the ordering check must FAIL even
        # though a naive unbounded search would find the limiter call and
        # wrongly pass.
        bounded_stub = (
            "# stub: the refusal call is inside the route body; the only\n"
            "# limiter-shaped call lives in a later def (must not count).\n"
            "_pw_account_refusals = {}\n"
            "def _password_account_saturated(username) -> bool:\n"
            "    return False\n"
            "def _password_refuse_account(username) -> None:\n"
            "    _pw_account_refusals[username] = 1\n"
            "def _password_rate_limited(ip) -> bool:\n"
            "    return False\n"
            "async def _refuse_private_launch_browser_login(request, allow_native=True) -> None:\n"
            "    return None\n"
            "async def auth_password_login(request, body):\n"
            "    _refuse_private_launch_browser_login(request, allow_native=True)\n"
            "\n"
            "def _later_helper(username, ip) -> None:\n"
            "    # this call is OUTSIDE the route body; the bound (next\n"
            "    # column-0 def) must exclude it.\n"
            "    if _password_rate_limited(ip) and _password_account_saturated(username):\n"
            "        _password_refuse_account(username)\n"
        )
        self._write(
            "hermes_cli/dashboard_auth/routes.py",
            bounded_stub,
        )
        result = self.run_script([])
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("MISSING: routes.py auth_password_login ordering", result.stdout)
        self.assertIn("CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL", result.stdout)


if __name__ == "__main__":
    unittest.main()
