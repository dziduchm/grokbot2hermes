# G2C run-alerts reapply kit, v0.23.2 target (reference copy)

This directory is a reference copy of the kit that was prepared 20 Nov 2026
for the Hermes `v0.23.2` base. It is kept so the v1.0.0 kit's provenance is
auditable side by side; the v0.23.2 era is no longer the primary target.
The README below is the original, genericised: absolute operator paths are
removed (they carried no functional value) and fix-round log locations are
summarised instead of listed. The patch and the check script are
GENERICISED COPIES, not byte-identical ones: fix round 1 (9 Dec 2026)
applied the same three operator-literal substitutions that round 1 of the
v1.0.0 kit port made (tailnet hostname -> `webapp.example.invalid`,
sender sibling path -> `G2C_TEST_SENDER_PATH` env default, fixture home
path -> a `/var/lib/...` path with the same shape properties), so this
public repo never carries the operator-identifying bytes. Fix round 2
(9 Dec 2026) added one more pass of the same kind: the operator's personal
name in the emitter module docstring became "the operator", and the old
trial-home fixture label became a neutral `trial-home` / `trialprofile`
pair (same shape properties: the fixture home stays longer than 64
characters and ends in `profiles/<name>`). Fix round 4 (9 Dec 2026)
scrubbed the remaining review-identity tags (review-finding tags and
docstring prefixes became "review finding PN" wording) and made the
check script's shipped runtime defaults neutral placeholders (profile
list `alpha,beta,gamma`, ledger default `$HOME/.g2c/alerts.jsonl`, both
env-overridable), so no internal agent identity or operator pipeline
path remains. For provenance
the ORIGINAL sha256s of the historical artifacts are recorded here:

- original (operator-machine) patch:
  `199b158d74caec17b3164f3a7fe8056e96e24c4c15c5d45b976834ca518d1d13`
- original check script:
  `65453ec29b92f94edd8ec89eb1c36a1785eab5c0cb2aacc3e00a19eebb5a410b`

The scrubbed copies shipped here hash to (fix round 2 updated both bytes;
each `.sha256` sidecar carries the hash of the file next to it):

- scrubbed patch (final shipped bytes:
  `cd680f5ddbbf6c9868c8e5a46b28491a26f5da2daae62aa6bfd3c5fafc81bdd4`;
  fix-round-2 final was
  `6fc6defdb5abf1283e245128286b6075e15dcb65185c90b765d7c868a6da48d2`;
  fix-round-2 intermediates: name/label scrub
  `3330eea67081dc8ace14a13410d4e2c6412062a23aaf0388acc90edbc54971b1`,
  round-1 genericised
  `80436447bdb200ec5a706232198592480205f551c275747bb19b03261bc9daa9`)
- scrubbed check script: recorded below in the script section.

Integrity check from INSIDE this directory (the sidecars carry bare file
names, so `shasum -c` works without a `cd` up to a parent):

    cd hermes-kit/v0.23.2 && shasum -a 256 \
      -c patch-g2c-onto-v0.23.2.patch.sha256 check-g2c-run-alerts-v0232.sh.sha256

The shipped patch was re-verified on this round's fresh detached
`ae2a81cc` worktree: `git apply --check` and `git apply --3way --check`
both exit 0, the real `--3way` apply stages 19 paths with 0 left
unstaged, and `git write-tree` reproduces
`47168b6fa01fc7d9ae3e854a66ae30071140cbbb` (re-verified after the fix
round 4 review-name scrub; earlier scrub trees: the round-2 final
`95e415b92f1c59881879963d16b311152967a236` and the name/label-only
scrub `664725089ef16e69ec830a41d952a3e5e3b3a340`). The check script pin below
belongs to these scrubbed bytes (the review asked for exactly that: the
pin must be the tree THIS copy of the patch produces, so that "apply,
then run the check script" holds for every operator using this copy).

## Contents (as shipped)

- `patch-g2c-onto-v0.23.2.patch`: single squashed binary-safe diff
  (`git diff --binary ae2a81cc <head>`), 19 files (14 modified, 5 added).
  sha256: `cd680f5ddbbf6c9868c8e5a46b28491a26f5da2daae62aa6bfd3c5fafc81bdd4`
  (recorded in `patch-g2c-onto-v0.23.2.patch.sha256`). History: regenerated
  for fix round 1 (genericised); the round-2 scrubs (the name/label scrub,
  then a kit-added ftp fixture domain) changed the bytes again; fix round 4
  scrubbed the remaining review-identity tags and renamed the test-only
  profile examples to neutral alpha/beta/gamma, changing the bytes once
  more - the shipped hash above is the FINAL one; the original
  operator-machine bytes hash to
  `199b158d74caec17b3164f3a7fe8056e96e24c4c15c5d45b976834ca518d1d13`
  and the round-1 genericised intermediate to `80436447bdb200ec5a706232198592480205f551c275747bb19b03261bc9daa9`
  (both recorded above). Verified after regeneration: `git apply --check`
  and `git apply --3way --check`
  accepted it cleanly on a pristine detached `ae2a81cc` worktree (exit 0,
  worktree unchanged). It is NOT accepted on the feature head `3342d0f`,
  only on `ae2a81cc` - that is the point of the kit.
- `check-g2c-run-alerts-v0232.sh`: read-only tree check. Carries the exact
  tree identity pin: `git -C "$root" rev-parse HEAD^{tree}` must equal
  `47168b6fa01fc7d9ae3e854a66ae30071140cbbb` (the tree the SHIPPED
  scrubbed copy of the patch produces on `ae2a81cc`; re-pinned for fix
  round 2 and again for fix round 4 - see the verification note above -
  because those scrubs changed the patch bytes and thus the apply tree).
  On top of the identity pin it keeps every
  structural grep (the two feature modules present, `web_server.py` import
  + include of `_webapp_run_approvals_routes.router`, `web_server_app.py`
  `run_alerts_emitter.start_once(app)` hook, `gateway_launchd.py`
  `_set_private_plist_mode`, zero leftover merge markers in
  `hermes_cli/web_server.py` and `hermes_cli/gateway_launchd.py`) and the
  behavioral marker greps from the old kit's `check-g2c-run-alerts.sh`:
  `_SERVED_KINDS`, `timeout_s`, `card-`, `SUPPRESS_KEY_SUFFIX`,
  `suppressed_seen`, the emitter start log line, `hermes.deepLinkHash`,
  `_pw_account_refusals`, `_password_account_saturated`,
  `_password_refuse_account`, plus the two suite-presence checks.
  Optional `--runtime` mode (call AFTER the restart, with
  `G2C_PRE_RESTART_LINES` from the pre-restart agent.log line count)
  requires the exact emitter line in `~/.hermes/logs/agent.log` among
  lines written after the restart; absent means stop and investigate.
  The expected emitter line is built from `G2C_EXPECTED_PROFILES`
  (default `alpha,beta,gamma`), `G2C_EXPECTED_INTERVAL_SECS` (default
  `30.0`) and `G2C_EXPECTED_LEDGER` (default `$HOME/.g2c/alerts.jsonl`)
  - neutral placeholders; the operator overrides them with the deployed
  config values at proof time.
  Fail-closed hardening history (carried forward by the v1.0.0 script):
  fix round 1 added the whole-log fallback; fix round 2 replaced it with
  the required-integer refusal (unset/empty/non-integer/zero/negative fail
  closed without scanning); fix round 3 added the leading-zero refusal
  (`00` collapses to a whole-log scan, `012` misreads as octal, `08`/`09`
  error in arithmetic; review round 2, finding 1); fix round 4 (kit-era
  round 4) added
  the 16-or-more-character refusal (bash 3.2 64-bit `$(( ))` wraps
  silently past intmax, so a hand-corrupted 2^64 value could turn
  `tail -n +$((pre + 1))` back into a whole-log or small-offset scan;
  review round 3, finding 1); max accepted `999999999999999`.
  The round-4 test matrix: fail-closed with zero log access for
  unset/empty/0/00/012/08/09/-3/abc/3.5/` 12`/`+12`/`12 ` and for
  18446744073709551616 (2^64) plus several intmax neighbours, against the
  round-3 fake log, the bait log (emitter line early AND late, lines 7 and
  22) and a no-log home; valid offsets pass 13/10 and 6/21; missing
  offsets 14/20/999/999999999999999 and 22/30; valid-value no-log edges;
  /bin/bash 3.2 wraparound arithmetic probed in the transcript; every
  invalid value's three outputs byte-identical (cmp-verified).
  sha256:
  `46f2c6b4cc0aab272e805df473d7d0e10d29031a513e7426ab5a1c6c7b597d89`
  (recorded in `check-g2c-run-alerts-v0232.sh.sha256`; fix round 2
  re-pinned the tree line (twice, final round included) and fix round 4
  re-pinned it again for its review-name scrub and made the runtime
  defaults neutral, which changed the bytes - see above.
  Note: the shipped script copy is itself a genericised reference like the
  patch: fix rounds 1-2 removed the operator-home literals from its
  documented default and re-pinned the tree, so the historical sha256
  `65453ec29b92f94edd8ec89eb1c36a1785eab5c0cb2aacc3e00a19eebb5a410b`
  is provenance, not the shipped hash).

## Branch provenance

- Base: `ae2a81ccc00e9b7c06301523e5bb09608397149c` (v0.23.2 as installed).
- Merged: `3342d0f1619624bba7ca9eaadf781a4bb027a336` (g2c run-alerts, 20
  commits over merge base `2bd378ed1b8d6bf2192cb26e0a55ff3091e6bd19`).
- Merge commit: `7b7d5fabe97c32df2049d8024ef8bc4e52853cf5`
  (`git merge --no-ff`, two planned conflicts resolved per plan).
- Port fix: `aff2420320b56a911805050773c6022e339e359f` ("Port fix: teach
  CanonicalPendingPrompt the run-approvals binding fields": merged
  `session_pending_controls.register` stamps `display_redacted` and
  `action_digest` on pending prompts, and v0.23.2's strict
  `CanonicalPendingPrompt` contract (extra_forbidden) needed the two
  optional fields to accept them).
- Fix round 1 head: `c90239c0da19210598dc8ef748ca310338191df9` - one
  commit on top ("Port fix: autouse fixture clears run-approvals
  bound/attach tokens between emitter tests"), tree
  `3e03bcdef9548b3e8f0c91c2f48a45fff7cc7e74`, the tree the round-1
  regenerated patch produced on the operator machine. Fix round 2 of this
  repo scrubbed the patch bytes (apply tree became
  `95e415b92f1c59881879963d16b311152967a236`), fix round 4 scrubbed the
  remaining review-identity tags and profile names again (apply tree
  `47168b6fa01fc7d9ae3e854a66ae30071140cbbb`), and the check script pin
  follows the round-4 bytes (see the verification note above).

## How it was applied

Backup, apply, single squashed commit on
`local/g2c-run-alerts-on-v0.23.2` with a fixed message, check script,
config opt-out, one kickstart, verification, rollback (operator plan under
the run folder; short form: branch at `ae2a81cc`, `git apply --3way`,
`git add` the 19 explicit paths, commit, run the check script). On any
conflict: stop, reset to the base, clean any of the 5 new patch paths left
untracked, confirm the tree, work from the backup.

One disclosure from round 1 (review finding 1, worth knowing for the same
pattern everywhere): the six gateway-side suites were exercised as six
separate invocations and a combined run in one process then failed
"1 failed, 161 passed" - the process-global `wrap._bound_tokens` leak left
by the earlier `test_webapp_run_approvals.py` suite. Fix round 1 added the
autouse fixture (clears `wrap._bound_tokens` / `wrap._attach_tokens` under
`wrap._token_lock` before and after each emitter test); the six suites in
one process then passed 162/162. The v1.0.0 port keeps that fixture.

## Test evidence summary

Runs from the scratch clone with `PYTHONDONTWRITEBYTECODE=1`, interpreter a
scratch-local venv (python 3.14.9, pytest 9.1.1 + pytest-asyncio, and from
fix round 1 the full v0.23.2 core dependency set exact-pinned from the
tree's pyproject, which is what the peer-probe child processes resolve
against). Fix round 2 (authoritative): per-suite logs, counts table and
the env records per side; nothing under the installed Hermes checkout was
used. Port: 498 passed / 0 failed / 1 skipped; pristine base: 379 / 0 / 1;
delta 119 = the merge-added test count; every shared suite passed
identically on both trees. Combined six-in-one run, plan order: 162 passed
(emitter 38, run-approvals page 52, dashboard password login 25, launchd
refresh reporting 3, run control digest 12, local viewer events turn 32).
The four peer-probe suites that failed identically on BOTH trees in round
1 (`ModuleNotFoundError: No module named 'ruamel'` from a scrubbed child
env) went green once the exact pyproject pins were installed as a set in
the scratch venv.
