#!/usr/bin/env bash
# check-g2c-run-alerts-v1.0.0.sh
# Post-apply tree check for the G2C run-alerts port onto Hermes v1.0.0.
#
# Read-only. Static mode exits 0 when the checkout carries every wired
# integration point of the port; exits non-zero on the first missing piece.
#
# Identity: the exact TREE pin (git rev-parse HEAD^{tree}) is the identity
# check, exactly as in the v0.23.2 script. The apply lands the patch as ONE
# squashed commit whose commit id never equals a scratch SHA (the scratch
# commit does not exist in the installed repo's object store), but the tree
# is content addressed: after the apply, HEAD^{tree} must equal the port
# tree below, whatever the final commit id is. Because an editable install
# RUNS the working tree rather than HEAD, the tree pin is additionally
# guarded by a clean-tree requirement (tracked changes fail closed).
#
# Pins (port branch local/g2c-run-alerts-on-v1.0.0 in the porting scratch
# clone, port fix rounds 2-4 of 2026-12-09 plus the follow-up commit that
# dropped the one unused noqa: E501 directive ruff flagged (RUF100); earlier
# rounds scrubbed the operator and review-identity literals out of the port
# sources and round 2 also genericised a kit-added ftp fixture domain; head
# and tree moved with every scrub):
#   base        2e0157dd930767521e3f9ed1a7f61a7b59a0576d  (Hermes v1.0.0)
#   port head   ca257a2043336185d589c1251c3b0a5ed4fe1007
#   port tree   5af6ead83fe4ed76904c5c636a957c26494ea2c9
#
# G2C_EXPECTED_TREE (optional): temporary override of the tree pin, for
# fake-tree unit tests only. It must be exactly 40 lowercase hex characters
# or the script refuses everything (fail closed). Do NOT set it in
# production use; unset means the pinned port tree above.
#
# Runtime mode (--runtime): additionally requires the exact emitter start
# line in the agent log, only for lines written after the last restart.
# G2C_PRE_RESTART_LINES (the agent.log line count captured before the
# restart) is REQUIRED to be a positive integer of at most 15 characters
# (max accepted 999999999999999) AFTER the value is trimmed of leading and
# trailing blanks (space and tab only: macOS wc -l pads its count with
# leading spaces, so the padded form is tolerated and the trimmed count is
# what validates, what the arithmetic uses and what the tail starts from;
# the FAIL line always reports the ORIGINAL value). After trimming, unset,
# empty or blank-only, non-integer, zero, any leading-zero form (00, 012,
# 08, 09), interior whitespace or any value of 16 or more characters
# makes this mode FAIL CLOSED (a clear FAIL line, exit non-zero) WITHOUT
# scanning the log. Rationale (carried from the v0.23.2 script's review
# rounds): leading-zero forms pass a digits-only check but are octal/error
# in $(( )) arithmetic (012 scans two lines early; 00 collapses to a
# whole-log scan); values of 16+ characters can wrap 64-bit arithmetic
# ((2^64) wraps onto a small offset) and resurrect the eliminated
# whole-log false pass. Bash 3.2 is the interpreter floor.
#
# The expected emitter line is built from env with documented HOME-relative
# defaults (no operator names or pipeline paths are hard-coded in this copy).
# The shipped profile and ledger defaults are NEUTRAL PLACEHOLDERS: the
# operator sets these env vars to the deployed webapp.run_alerts config
# values at proof time (documented, fail-closed defaults):
#   G2C_EXPECTED_PROFILES     default alpha,beta,gamma (neutral placeholder;
#                             the operator overrides with the real list)
#   G2C_EXPECTED_INTERVAL_SECS  default 30.0 (the emitter logs the config
#                             interval through float(...), so 30 logs as
#                             30.0; the line embeds "<value>s")
#   G2C_EXPECTED_LEDGER       default $HOME/.g2c/alerts.jsonl (the operator
#                             overrides with the deployed outbox path)
#   G2C_AGENT_LOG             default $HOME/.hermes/logs/agent.log
#
# Usage:
#   bash check-g2c-run-alerts-v1.0.0.sh [repo-root] [--runtime]
#   (repo-root defaults to the current directory; --runtime may also come first)
set -u

root="."
runtime=0
seen_root=0
for arg in "$@"; do
    case "$arg" in
        --runtime) runtime=1 ;;
        # NIT-3 (round-2 review): any other dash-prefixed token is a typo or
        # a mis-ordered option (e.g. "--runime", a stray "-p", a duplicated
        # flag behind the root): print usage and exit 2 instead of silently
        # treating it as repo-root.
        -*) echo "USAGE: bash check-g2c-run-alerts-v1.0.0.sh [repo-root] [--runtime] (unexpected option: $arg)"; exit 2 ;;
        *)
            # NIT-3: a second positional token would silently override the
            # repo-root; refuse it with the same usage line.
            [ "$seen_root" -eq 0 ] || {
                echo "USAGE: bash check-g2c-run-alerts-v1.0.0.sh [repo-root] [--runtime] (unexpected second positional argument: $arg)"
                exit 2
            }
            seen_root=1
            root="$arg" ;;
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

# 1. Exact tree identity.
expected_tree="${G2C_EXPECTED_TREE:-5af6ead83fe4ed76904c5c636a957c26494ea2c9}"
if [ "${#expected_tree}" -eq 40 ] && [ -z "$(printf '%s' "$expected_tree" | tr -d '0123456789abcdef')" ]; then
    tree_now=$(git -C "$root" rev-parse 'HEAD^{tree}' 2>/dev/null)
    if [ "$tree_now" = "$expected_tree" ]; then
        echo "OK: HEAD^{tree} == $expected_tree"
    else
        echo "MISSING: HEAD^{tree} != $expected_tree (got: ${tree_now:-git-error})"
        err=1
    fi
else
    echo "FAIL: G2C_EXPECTED_TREE override must be 40 lowercase hex chars (got: ${expected_tree:-empty}); NOT checking the tree (fail closed)"
    err=1
fi

# 1b. Clean tracked tree. The identity check pins HEAD^{tree}, but an
#     editable install executes the WORKING tree, so tracked changes must
#     fail closed even when HEAD itself carries the pinned tree.
#     Untracked files stay allowed (they are never what an editable
#     install imports); a non-git root already failed check 1.
dirty=$(git -C "$root" status --porcelain --untracked-files=no 2>/dev/null)
if [ -n "$dirty" ]; then
    echo "FAIL: tracked working-tree changes present (the editable install runs the working tree, not HEAD):"
    echo "$dirty" | cut -c -100 | sed 's/^/  /'
    err=1
else
    echo "OK: working tree clean (no tracked changes)"
fi

# 2. Feature modules present, marker greps for the wired feature strings
#    (v0.23.2 set plus the v1.0.0 repoint set: the store-edge reads in the
#    run-approvals page, the digest guards in the control modules, the
#    private plist mode marker the v0.23.2 script carried, and the
#    refusal-before-limiter ordering inside the password login route).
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
need_grep "webapp_run_approvals.py reads via authority_store (v1.0.0 store edge)" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "authority_store"
need_grep "webapp_run_approvals.py reads via admissions.match (v1.0.0 store edge)" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "admissions.match"
need_grep "webapp_run_approvals.py carries action_digest" \
    "$root/hermes_cli/web_routers/webapp_run_approvals.py" \
    "action_digest"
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
    "_set_private_plist_mode"
need_grep "session_pending_controls.py has action_mismatch refusal" \
    "$root/gateway/session_pending_controls.py" \
    "action_mismatch"
need_grep "session_pending_controls.py rejects non-ASCII digests (shape guard)" \
    "$root/gateway/session_pending_controls.py" \
    "isascii"
need_grep "api_server_authority_runs.py binds expected_digest" \
    "$root/gateway/platforms/api_server_authority_runs.py" \
    "expected_digest"
need_file "$root/tests/hermes_cli/test_run_alerts_emitter.py"
need_file "$root/tests/hermes_cli/test_dashboard_auth_password_login.py"

# 2b. Password login ordering INSIDE the route body: the v1.0.0 private
#     launch-browser refusal call must come BEFORE the G2C per-account
#     limiter call in auth_password_login (conflict region 7). Def-statement
#     order proves nothing about the route; the call sites do. Each call-site
#     search is bounded at the next column-0 "def" (NIT-1, round-2 review):
#     a limiter-shaped call inside some later function body must not satisfy
#     the route-body requirement.
routes_file="$root/hermes_cli/dashboard_auth/routes.py"
route_line=$(grep -nF -m1 -- "async def auth_password_login" "$routes_file" 2>/dev/null | cut -d: -f1)
if [ -n "$route_line" ]; then
    rel_refusal=$(tail -n "+$route_line" "$routes_file" 2>/dev/null \
        | awk 'NR>1 && /^(async[[:space:]]+)?def[[:space:]]/ {exit}
               /_refuse_private_launch_browser_login\(/ && $0 !~ /^[[:space:]]*(async[[:space:]]+)?def[[:space:]]+_refuse_private_launch_browser_login\(/ {print NR; exit}')
    rel_limiter=$(tail -n "+$route_line" "$routes_file" 2>/dev/null \
        | awk 'NR>1 && /^(async[[:space:]]+)?def[[:space:]]/ {exit}
               /_password_account_saturated\(/ && $0 !~ /^[[:space:]]*def[[:space:]]+_password_account_saturated\(/ {print NR; exit}')
    if [ -n "$rel_refusal" ] && [ -n "$rel_limiter" ]; then
        abs_refusal=$((route_line + rel_refusal - 1))
        abs_limiter=$((route_line + rel_limiter - 1))
        if [ "$abs_refusal" -lt "$abs_limiter" ]; then
            echo "OK: routes.py auth_password_login calls the launch-browser refusal (line $abs_refusal) before the G2C account limiter (line $abs_limiter)"
        else
            echo "MISSING: routes.py auth_password_login ordering of the launch-browser refusal call before the G2C account limiter call (route line $route_line, refusal $abs_refusal, limiter $abs_limiter)"
            err=1
        fi
    else
        echo "MISSING: routes.py auth_password_login ordering: refusal call (lines beyond $route_line: ${rel_refusal:-none}) or G2C account limiter call (${rel_limiter:-none}) not found"
        err=1
    fi
else
    echo "MISSING: routes.py does not define auth_password_login"
    err=1
fi

# 3. web_server.py must import the run-approvals router module and include it.
need_grep "web_server.py imports webapp_run_approvals router" \
    "$root/hermes_cli/web_server.py" \
    "webapp_run_approvals as _webapp_run_approvals_routes,"
need_grep "web_server.py includes _webapp_run_approvals_routes.router" \
    "$root/hermes_cli/web_server.py" \
    "app.include_router(_webapp_run_approvals_routes.router)"

# 4. web_server_app.py must wire the run-alerts emitter start_once hook into
#    the v1.0.0 lifespan startup.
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

# 6. Optional runtime mode. Expected line built from env (defaults above).
if [ "$runtime" -eq 1 ]; then
    profiles="${G2C_EXPECTED_PROFILES:-alpha,beta,gamma}"
    interval="${G2C_EXPECTED_INTERVAL_SECS:-30.0}"
    ledger="${G2C_EXPECTED_LEDGER:-$HOME/.g2c/alerts.jsonl}"
    agent_log="${G2C_AGENT_LOG:-$HOME/.hermes/logs/agent.log}"
    emitter_line=$(printf 'run-alerts emitter started: profiles=%s interval=%ss ledger=%s' \
        "$profiles" "$interval" "$ledger")
    # Trim leading and trailing blanks (space and tab only) BEFORE the value
    # guard: macOS wc -l pads its count with leading spaces, so the captured
    # value can arrive padded ("   wc -l output"). The trim is a
    # per-character loop over exactly the two blank characters (bash 3.2
    # safe, no external tools) and never removes anything else: any other
    # byte (a carriage return, interior whitespace like "68 52") is left in
    # place and still fails the digit-only case guard below. The TRIMMED
    # count is what validates, what the arithmetic uses and what the tail
    # starts from; the FAIL lines always report the ORIGINAL value.
    pre="${G2C_PRE_RESTART_LINES:-}"
    sp=" "
    tab=$(printf '\t')
    pre_trim="$pre"
    while [ -n "$pre_trim" ]; do
        first="${pre_trim%"${pre_trim#?}"}"
        if [ "$first" != "$sp" ] && [ "$first" != "$tab" ]; then
            break
        fi
        pre_trim="${pre_trim#?}"
    done
    while [ -n "$pre_trim" ]; do
        last="${pre_trim#"${pre_trim%?}"}"
        if [ "$last" != "$sp" ] && [ "$last" != "$tab" ]; then
            break
        fi
        pre_trim="${pre_trim%?}"
    done
    case "$pre_trim" in
        ''|*[!0-9]*|0|0[0-9]*|????????????????*)
            echo "FAIL: G2C_PRE_RESTART_LINES must be a positive integer (the pre-restart agent.log line count); got: ${pre:-<unset>}; NOT scanning the log (fail closed)"
            err=1
            ;;
        *)
            if [ ! -f "$agent_log" ]; then
                echo "MISSING: $agent_log not found (emitter start lines NEVER appear in gateway.log; check agent.log)"
                err=1
            elif tail -n +"$((pre_trim + 1))" -- "$agent_log" | grep -qF -- "$emitter_line" 2>/dev/null; then
                echo "OK: exact emitter line in agent.log after the restart (lines beyond $pre_trim)"
                echo "OK: expected emitter line was: $emitter_line"
            else
                echo "MISSING: exact emitter line after the restart (lines beyond $pre_trim): STOP and investigate"
                err=1
            fi
            ;;
    esac
fi

if [ "$err" -eq 0 ]; then
    echo "CHECK-G2C-RUN-ALERTS-V1.0.0: PASS"
else
    echo "CHECK-G2C-RUN-ALERTS-V1.0.0: FAIL"
fi
exit "$err"
