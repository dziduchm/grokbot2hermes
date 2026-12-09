#!/usr/bin/env bash
# check-g2c-run-alerts-v0232.sh
# Post-apply tree check for the G2C run-alerts reapply onto Hermes v0.23.2.
#
# Read-only. Static mode exits 0 when the checkout carries every wired
# integration point of the port; exits non-zero on the first missing piece.
#
# Identity check: the exact TREE pin (git rev-parse HEAD^{tree}) replaces the
# old kit's HEAD equality checks (HEAD == 3342d0f, HEAD == 2954e0b). Those were
# dropped because the apply lands the patch as ONE new squashed commit whose
# commit id never equals any scratch SHA (the scratch SHA does not even exist
# in the installed repo's object store). The new exact identity is the tree:
# after plan section 3 the installed HEAD^{tree} must equal the scratch port
# tree below, whatever the final commit id is. The marker greps from the old
# kit are re-added on top (paths re-based to $root) so the wired feature
# strings are pinned, not just the two hook sites.
#
# Runtime mode (--runtime): additionally requires the exact emitter line in
# ~/.hermes/logs/agent.log. ONLY valid after the plan section 6 kickstart:
# set G2C_PRE_RESTART_LINES (the agent.log line count captured in plan
# section 0, before the apply) so the grep only sees lines written after the
# restart. The variable is REQUIRED to be a positive integer of at most 15
# characters (max accepted 999999999999999): unset, empty, non-integer,
# zero, negative, any leading-zero form (00, 012, 08, 09) or any value of
# 16 or more characters makes this mode FAIL CLOSED (a clear FAIL line,
# exit non-zero) WITHOUT scanning the log. Leading-zero forms are
# rejected with their own case
# branch (review round 2, finding 1): they are all digits, so the digits
# check alone passes them, and arithmetic reinterprets them as octal (012
# would scan two lines early) or errors (08, 09), while 00 collapses to a
# whole-log scan - the same false-pass mode the removed whole-log fallback
# had (review round 1, finding 3: it could exit 0 on a line from an
# earlier restart, which is not a post-restart pass). Values of 16 or
# more characters are rejected for a second reason (review round 3,
# finding 1): /bin/bash 3.2, the interpreter the plan's section 7 uses,
# does 64-bit arithmetic that wraps silently past intmax
# (9223372036854775807), so a hand-corrupted 20-digit value such as
# 18446744073709551616 (2^64) could wrap $((pre + 1)) back onto a small
# offset or the whole log and resurrect the eliminated whole-log false
# pass. Capping at 15 characters keeps $((pre + 1)) at most
# 1000000000000000, far below intmax in any bash. The apply plan
# section 7 calls this mode.
#
# Usage:
#   bash check-g2c-run-alerts-v0232.sh [repo-root] [--runtime]
#   (repo-root defaults to the current directory; --runtime may also come first)
set -u

root="."
runtime=0
for arg in "$@"; do
    case "$arg" in
        --runtime) runtime=1 ;;
        *) root="$arg" ;;
    esac
done

err=0

need_file() {
    if [ ! -f "$1" ]; then
        echo "MISSING FILE: $1"
        err=1
    else
        echo "OK: file present: $1"
    fi
}

need_grep() {
    # $1 = label, $2 = file, $3 = fixed-string pattern
    if grep -qF -- "$3" "$2" 2>/dev/null; then
        echo "OK: $1"
    else
        echo "MISSING: $1"
        err=1
    fi
}

# 1. Exact tree identity (replaces the dropped HEAD equality; see header).
# The pin is the tree the SHIPPED copy of the patch produces on ae2a81cc
# (genericised + scrubbed reference bytes, fix rounds 1-4; re-pinned
# 2026-12-09 so that "apply, then run this check" holds for this copy).
scratch_tree="47168b6fa01fc7d9ae3e854a66ae30071140cbbb"
tree_now=$(git -C "$root" rev-parse 'HEAD^{tree}' 2>/dev/null)
if [ "$tree_now" = "$scratch_tree" ]; then
    echo "OK: HEAD^{tree} == $scratch_tree (scratch port tree)"
else
    echo "MISSING: HEAD^{tree} != $scratch_tree (got: ${tree_now:-git-error})"
    err=1
fi

# 2. The two feature modules must exist in the tree, and the old kit's
#    marker greps must pass (adjusted from $HERMES_HOME to $root; the old
#    HEAD equality is intentionally NOT restored - the tree pin above is the
#    identity check now).
need_file "$root/hermes_cli/web_routers/run_alerts_emitter.py"
need_file "$root/hermes_cli/web_routers/webapp_run_approvals.py"
need_grep "webapp_run_approvals.py has _SERVED_KINDS" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "_SERVED_KINDS"
need_grep "webapp_run_approvals.py has timeout_s" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "timeout_s"
need_grep "webapp_run_approvals.py has the card- anchor" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "card-"
need_grep "run_alerts_emitter.py has SUPPRESS_KEY_SUFFIX" \
    "$root/hermes_cli/web_routers/run_alerts_emitter.py" \
    "SUPPRESS_KEY_SUFFIX"
need_grep "run_alerts_emitter.py has suppressed_seen" \
    "$root/hermes_cli/web_routers/run_alerts_emitter.py" \
    "suppressed_seen"
need_grep "run_alerts_emitter.py has the start log line" \
    "$root/hermes_cli/web_routers/run_alerts_emitter.py" \
    "run-alerts emitter started"
need_grep "login_page.py has hermes.deepLinkHash" \
    "$root/hermes_cli/dashboard_auth/login_page.py" \
    "hermes.deepLinkHash"
need_grep "routes.py has _pw_account_refusals" \
    "$root/hermes_cli/dashboard_auth/routes.py" \
    "_pw_account_refusals"
need_grep "routes.py has _password_account_saturated" \
    "$root/hermes_cli/dashboard_auth/routes.py" \
    "_password_account_saturated"
need_grep "routes.py has _password_refuse_account" \
    "$root/hermes_cli/dashboard_auth/routes.py" \
    "_password_refuse_account"
need_grep "gateway_launchd.py defines _set_private_plist_mode" \
    "$root/hermes_cli/gateway_launchd.py" \
    "def _set_private_plist_mode"
need_file "$root/tests/hermes_cli/test_run_alerts_emitter.py"
need_file "$root/tests/hermes_cli/test_dashboard_auth_password_login.py"

# 3. web_server.py must import the run-approvals router module and include it
#    after the v0.23.2 relay proxy and peer routers.
need_grep "web_server.py imports webapp_run_approvals router" \
    "$root/hermes_cli/web_server.py" \
    "webapp_run_approvals as _webapp_run_approvals_routes,"
need_grep "web_server.py includes _webapp_run_approvals_routes.router" \
    "$root/hermes_cli/web_server.py" \
    "app.include_router(_webapp_run_approvals_routes.router)"

# 4. web_server_app.py must wire the run-alerts emitter start_once hook.
need_grep "web_server_app.py wires run_alerts_emitter.start_once(app)" \
    "$root/hermes_cli/web_server_app.py" \
    "alerts_task = run_alerts_emitter.start_once(app)"

# 5. Old merge-conflict markers must be gone from the two resolved files.
#    Scoped: other files intentionally keep plain '======' document separators.
for f in "$root/hermes_cli/web_server.py" "$root/hermes_cli/gateway_launchd.py"; do
    if grep -qE '^(<{7}|={7}|>{7})' "$f" 2>/dev/null; then
        echo "LEFTOVER MERGE MARKERS in $f"
        err=1
    else
        echo "OK: no old conflict markers in $f"
    fi
done

# 6. Optional runtime mode: the hard pass condition of plan section 7. Only
#    valid AFTER the section 6 kickstart. The expected line is built from
#    env with neutral shipped defaults (no operator names or pipeline paths
#    are hard-coded): the operator sets these variables to the deployed
#    webapp.run_alerts config values at proof time:
#      G2C_EXPECTED_PROFILES      default alpha,beta,gamma (neutral
#                                 placeholder; override with the real list)
#      G2C_EXPECTED_INTERVAL_SECS default 30.0
#      G2C_EXPECTED_LEDGER        default $HOME/.g2c/alerts.jsonl (override
#                                 with the deployed outbox path)
#    The emitter logs the interval as a float: config.interval_seconds
#    always passes through float(...)
#    (run_alerts_emitter.py line 807, env path line 842) into the
#    "interval=%ss" log format at line 733, so config interval 30 is logged
#    as 30.0s - the default line carries the float form.
if [ "$runtime" -eq 1 ]; then
    profiles="${G2C_EXPECTED_PROFILES:-alpha,beta,gamma}"
    interval="${G2C_EXPECTED_INTERVAL_SECS:-30.0}"
    ledger="${G2C_EXPECTED_LEDGER:-$HOME/.g2c/alerts.jsonl}"
    emitter_line=$(printf 'run-alerts emitter started: profiles=%s interval=%ss ledger=%s' \
        "$profiles" "$interval" "$ledger")
    agent_log="$HOME/.hermes/logs/agent.log"
    pre="${G2C_PRE_RESTART_LINES:-}"
    case "$pre" in
        ''|*[!0-9]*|0|0[0-9]*|????????????????*)
            echo "FAIL: G2C_PRE_RESTART_LINES must be a positive integer (plan section 0: the pre-restart agent.log line count); got: ${pre:-<unset>}; NOT scanning the log (fail closed)"
            err=1
            ;;
        *)
            if [ ! -f "$agent_log" ]; then
                echo "MISSING: $agent_log not found (emitter start lines NEVER appear in gateway.log; check agent.log)"
                err=1
            elif tail -n +"$((pre + 1))" -- "$agent_log" | grep -qF -- "$emitter_line" 2>/dev/null; then
                echo "OK: exact emitter line in agent.log after the restart (lines beyond $pre)"
            else
                echo "MISSING: exact emitter line after the restart (lines beyond $pre): STOP and investigate"
                err=1
            fi
            ;;
    esac
fi

if [ "$err" -eq 0 ]; then
    echo "CHECK-G2C-RUN-ALERTS-V0232: PASS"
else
    echo "CHECK-G2C-RUN-ALERTS-V0232: FAIL"
fi
exit "$err"
