# G2C run-alerts kit, Hermes v1.0.0 target

Prepared 9 Dec 2026 in a scratch clone (branch
`local/g2c-run-alerts-on-v1.0.0`), merged ONCE onto the pinned Hermes v1.0.0
base and delivered here as one squashed patch. Nothing in this kit was ever
applied to the installed Hermes checkout; all evidence comes from throwaway
git worktrees and the scratch clone. Zero installs were performed during the
port (the suites ran on a pre-existing venv from an earlier round, reused
read-only; see "Test evidence" below).

## Base, source and result (pins)

- Base: `2e0157dd930767521e3f9ed1a7f61a7b59a0576d` (Hermes `v1.0.0`,
  tree `92b4218df357eb66aac9c2b5184ef212bf77b39c`).
- Kit source: `d67bb61c8fea50f46b92978688fc4824c05b2ec0` (the old kit's
  port branch, `v0.23.2` `ae2a81ccc00e9b7c06301523e5bb09608397149c` plus the
  squashed G2C kit; merge base with v1.0.0 is again `ae2a81cc`).
- Port head: `ca257a2043336185d589c1251c3b0a5ed4fe1007` (the merge plus the
  round-1 fix commit, amended in fix rounds 2 and 4, plus the follow-up
  commit "fix(port): drop unused noqa E501"), port tree
  `5af6ead83fe4ed76904c5c636a957c26494ea2c9` - the tree this kit's check
  script and patch pin. Fix round 1 (2026-12-09, review round 1) genericised
  the three operator-machine test-source literals (see "Known notes"),
  made the emitter's config read fail closed, and added the non-ASCII
  digest shape guard; the tree pin moved accordingly. Fix round 2
  (2026-12-09, review round 2) scrubbed the remaining operator
  literals (a personal first name in the emitter module docstring and the
  old fixture-home label) and re-pinned head/tree again. Fix round 4
  (2026-12-09, review round 4) neutralised the remaining review-identity
  docstring tags into "review finding PN" wording and renamed the
  test-only profile examples to neutral alpha/beta/gamma; head/tree
  re-pinned again. Kit follow-up (2026-12-09): the port's one unused
  `# noqa: E501` directive was dropped from `run_alerts_emitter.py` (the
  project ruff config enables `RUF100` and does not select `E501`, so the
  directive was unused and flagged), and the check script now trims blank
  padding (space and tab) from `G2C_PRE_RESTART_LINES` before validating
  it; head/tree re-pinned.

## Contents

- `patch-g2c-onto-v1.0.0.patch`: ONE squashed binary-safe diff
  (`git diff --binary 2e0157dd930 ca257a204333`), 19 files (14 modified,
  5 added), 5991 lines. sha256:
  `f443509c99439f1917da20274e38fb140abb687766a5813ff3c0139148cf2e3a`
  (the noqa-drop follow-up hash; the chain of earlier hashes: fix round 4
  `36afbfead35dd0e2f709cc506914fe5c77b7ba82577be34244f3f6fb58e201aa`,
  round-1 `1ad56d87da49aaedcff98453c1af165793f7ab5f99bd40f81f8dfd2a2fff8910`,
  then round 2's operator-literal scrub
  `98c88c04864acebd7983b1566bdc84ac026981bcb4ae266b44c4f0140b6e7661` and
  the kit-added ftp fixture domain genericisation
  `a755678e2c11e4663313255eaae1688e98f0425c63d766a06e4ad6e0f2e4c532`).
  The sidecar carries bare file names: verify from INSIDE this directory
  with `shasum -a 256 -c patch-g2c-onto-v1.0.0.patch.sha256`. Verified
  after generation (re-done in fix round 2 and in the follow-up):
  `git apply --check` AND
  `git apply --3way --check` both exit 0 on a fresh pristine detached
  worktree at the base, with every modified file reported "Applied patch
  to ... cleanly"; applying it there stages all 19 paths and
  `git write-tree` reproduces tree
  `5af6ead83fe4ed76904c5c636a957c26494ea2c9` exactly (the pinned
  tree). It
  is NOT expected to apply cleanly onto any other base - that is the point
  of the kit. One benign `git apply` note: a hunk in
  `tests/hermes_cli/test_dashboard_auth_password_login.py` ends with a
  blank line at EOF (the merge already carries it).
- `check-g2c-run-alerts-v1.0.0.sh`: read-only post-apply tree check,
  static by default, `--runtime` for the post-restart emitter-line proof.
  Tree identity pin: `git -C "$root" rev-parse HEAD^{tree}` must equal
  `5af6ead83fe4ed76904c5c636a957c26494ea2c9`. On top of the identity pin it
  requires a clean tracked working tree (`git status --porcelain
  --untracked-files=no` empty: an editable install executes the working
  tree, so tracked drift must fail closed), keeps the structural greps of
  the v0.23.2 script (feature modules, `web_server.py` import + include of
  `_webapp_run_approvals_routes.router`, `web_server_app.py`
  `alerts_task = run_alerts_emitter.start_once(app)`, `gateway_launchd.py`
  `_set_private_plist_mode`, zero leftover merge markers in
  `hermes_cli/web_server.py` + `hermes_cli/gateway_launchd.py`, suite
  presence for `test_run_alerts_emitter.py` and
  `test_dashboard_auth_password_login.py`, the `_SERVED_KINDS` / `timeout_s`
  / `card-` / `SUPPRESS_KEY_SUFFIX` / `suppressed_seen` / emitter start line
  / `hermes.deepLinkHash` / `_pw_account_refusals` /
  `_password_account_saturated` / `_password_refuse_account` markers) and
  adds the v1.0.0-specific wiring proofs: the store-edge reads in the
  run-approvals page (`authority_store` + `admissions.match`),
  `action_digest` binding, the `action_mismatch` refusal and the
  non-ASCII `isascii()` shape guard in `gateway/session_pending_controls.py`,
  `expected_digest` in `gateway/platforms/api_server_authority_runs.py`, and
  the routes.py route-body ordering check: inside `auth_password_login` the
  `_refuse_private_launch_browser_login` call must sit BEFORE the G2C
  per-account limiter call (`_password_account_saturated(...)`); the
  unittest proves exactly this with a stub whose def-statement order is
  identical but whose call order is swapped - the check must (and does)
  refuse that stub. Static mode prints 29 OK lines on a pass: tree identity,
  clean-tree, 4 file-presence, 20 marker greps, the route-body ordering
  check and 2 marker-free sweeps. Runtime mode is fail closed exactly like
  the v0.23.2 round-4 script: `G2C_PRE_RESTART_LINES` must be a positive
  integer of at most 15 characters after the value is trimmed of leading
  and trailing blanks (space and tab only: macOS `wc -l` pads its count
  with leading spaces, which previously failed the check; capture with
  `count=$(wc -l < file | tr -d ' ')` or pass the padded output - the
  script trims it). Unset, empty or blank-only, non-integer, zero,
  negative, interior whitespace, any leading-zero form (`00`, `012`, `08`)
  or any value of 16+ characters makes it exit non-zero WITHOUT scanning
  the log (whole-log
  false pass, octal misread, $(( )) error and bash 3.2 64-bit wraparound
  are all eliminated; max accepted `999999999999999`), and the FAIL line
  always reports the original (untrimmed) value.
  `G2C_EXPECTED_TREE` is a documented override STRICTLY for fake-tree unit
  tests (this repo's `tests/test_check_g2c_run_alerts_v100.py`); leave it
  unset in production use. The script carries no absolute user paths: the
  expected emitter line is built from `G2C_EXPECTED_PROFILES`
  (default `alpha,beta,gamma` - a NEUTRAL PLACEHOLDER, not the deployed
  list: the operator overrides it with the real profile list at proof
  time),
  `G2C_EXPECTED_INTERVAL_SECS` (default `30.0`, the float form the emitter
  logs since `config.interval_seconds` passes through `float(...)`),
  `G2C_EXPECTED_LEDGER` (default `$HOME/.g2c/alerts.jsonl` - neutral
  placeholder; the operator overrides it with the deployed outbox path)
  and `G2C_AGENT_LOG` (default `$HOME/.hermes/logs/agent.log`).
  Bash 3.2 compatible (verified in the repo on the local /bin/bash).
  sha256 of the v0.23.2 reference script this one derives from is recorded
  under `hermes-kit/v0.23.2/`.
- Tests: `tests/test_check_g2c_run_alerts_v100.py` (repo root `tests/`)
  drives the real script against throwaway fixture trees: static pass/fail,
  the route-body ordering check (good stub, def-identical-but-call-swapped
  bad stub, and a stub without the route), the 40-hex `G2C_EXPECTED_TREE`
  guard (non-hex and wrong-length shapes AND a valid 40-hex tree that
  differs from the pinned one - which must FAIL), a non-git root case, a
  dirty-tracked-tree case, a write-nothing snapshot assertion (content
  hashes of the fixture tree and fake `$HOME` before/after; `.git/` is
  excluded because `git status` legitimately refreshes its own index) and
  the full fail-closed `G2C_PRE_RESTART_LINES` matrix plus the
  line-after-pre pass, the line-at-pre miss, the missing-log refusal and
  the env-line overrides (21 unittest cases, no pytest-only features; fix
  round 2 added the two argument-misorder usage tests and the
  route-body-search bound test; the follow-up added the blank-padded-count
  matrix: space-tab padded values pass the validation and scan beyond the
  trimmed count, while interior whitespace, blank-only and blank-padded
  zero / leading-zero / 16+ digit values still refuse without scanning,
  mirroring the macOS `wc -l` padding).

## The 19 files

Modified (14): `gateway/platforms/api_server_authority_runs.py`,
`gateway/run_turn_runner.py`, `gateway/session_authority.py`,
`gateway/session_controls.py`, `gateway/session_pending_controls.py`,
`hermes_cli/dashboard_auth/login_page.py`, `hermes_cli/dashboard_auth/routes.py`,
`hermes_cli/gateway_launchd.py`, `hermes_cli/web_server.py`,
`hermes_cli/web_server_app.py`, `tests/gateway/test_local_viewer_events_turn.py`,
`tests/hermes_cli/test_dashboard_auth_password_login.py`,
`tests/hermes_cli/test_launchd_refresh_reporting.py`,
`tui_gateway/contracts/canonical_sessions.py`.

Added (5): `hermes_cli/web_routers/run_alerts_emitter.py`,
`hermes_cli/web_routers/webapp_run_approvals.py`,
`tests/gateway/test_run_control_digest.py`,
`tests/hermes_cli/test_run_alerts_emitter.py`,
`tests/hermes_cli/test_webapp_run_approvals.py`.

## Conflict resolutions (8 regions)

Resolved by one rule: keep the v1.0.0/base semantics, add the kit's
increments.

1-2. `api_server_authority_runs.py` (validate + respond): optional
     `action_digest` allowed-set guard on validate; the respond side binds
     `expected_digest = body.get('action_digest')` and passes it through.
3. `session_authority.py` respond: `expected_digest` passthrough.
4-5. `session_controls.py` (choices + answer guards): optional
     `action_digest` set/get around the existing guard logic.
6. `session_pending_controls.py` respond: `expected_digest` validated (str,
     non-empty, len <= 128, ASCII-only) and compared with
     `hmac.compare_digest` against the prompt's `action_digest`; on a
     non-ASCII value the control refuses with the same shape refusal as any
     other invalid parameter (`hmac.compare_digest` raises TypeError on
     non-ASCII str, which `gateway/platforms/_shared.py` documents); on a
     value mismatch the control refuses with
     `AuthorityRefusal('action_mismatch')`.
7. `dashboard_auth/routes.py`: the v1.0.0
     `_refuse_private_launch_browser_login` refusal stays FIRST; the G2C
     per-account limiter (L2 AND rule) is appended after it. The check
     script pins the call order INSIDE the route body, not the def order.
8. `web_server_app.py` lifespan startup: BOTH the run-alerts task append
     (`alerts_task = run_alerts_emitter.start_once(app)`, placed before) and
     the upstream `cloud-list-at-boot` thread start are kept.

## v1.0.0 repoints (what moved between v0.23.2 and v1.0.0)

- `hermes_state_runtime` no longer exists: the kit page module now reads
  through the v1.0.0 store edge
  (`gateway.platforms.api_server_store.authority_store(authority).admissions.match(...)`,
  `include_retired=True` + `admission_conflict`/`not_found` on cardinality,
  mirroring v1.0.0's own `run_admission` semantics) with a local
  `_row(record) = asdict(record)` projection, replacing the raw
  `_read_ctx` SQL the kit carried for v0.23.2.
- `RuntimeStoreError` aliases `persistence.core.errors.AuthorityRefusal`.
- `tools.approval_context` -> `approval.context`; `tools.clarify_gateway`
  -> `approval.clarify_gateway` (test monkeypatch targets repointed to the
  moved modules, not through the compatibility shims).
- `tui_gateway.contracts.canonical_sessions.CanonicalPendingPrompt` already
  carries `timeout_s` upstream on v1.0.0; the kit's patch itself adds the
  `display_redacted` and `action_digest` fields to that contract (this
  README previously claimed all three were already upstream - only
  `timeout_s` is; the v0.23.2 round needed its own separate port-fix
  commit for the same reason).
- Kit emitter test fixtures now stamp run-relative ISO times (one day
  back from `datetime.now(UTC)`) instead of fixed `2026-11-09` bytes: the
  emitter's 14-day prune window (`PRUNE_DAYS = 14`) rots fixed fixture
  stamps about a month later, pruning the seeded records mid-test.

## How to apply

Same shape as the v0.23.2 plan: back up the checkout, branch at the pinned
base, apply with `git apply --3way`, add the 19 explicit paths, commit
single, run the check script (static), then after the next gateway restart
run it in `--runtime` mode with `G2C_PRE_RESTART_LINES` set to the
agent.log line count captured BEFORE the restart (macOS `wc -l` pads the
count with leading spaces: capture it as
`count=$(wc -l < $HOME/.hermes/logs/agent.log | tr -d ' ')` or pass the
padded output - the script trims it and any FAIL line reports the
original value). On any conflict: stop,
`git reset --hard 2e0157dd930...` on the branch, `git clean -f --` any of
the 5 new patch paths left untracked, confirm `git status --porcelain`
empty, and re-plan. Do NOT force-apply onto a moved base: regenerate the
kit instead. The check script refuses to pass without the exact tree AND a
clean tracked tree, so a half-applied or drifted tree can never look green.

## Test evidence (2026-12-09, current through fix round 4)

Interpreter: a pre-existing test venv from an earlier G2C round under the
operator's home, reused read-only (python 3.14.9, pytest 9.1.1; the
installed Hermes production runs Python 3.14.9 too - the repo checkout's
own `.venv` is a stale 3.13 dev venv and was NOT used; the brief's original
3.13 interpreter lacks `ruamel.yaml`, which the v1.0.0 conftest needs, and
installs were banned; see `interpreter-note.md` in the run folder). Env for
all runs: `PYTHONDONTWRITEBYTECODE=1`, `PYTHONPATH=<tree under test>`,
`-p no:cacheprovider`, cwd = the tested tree. The fix-round-4 suite logs
all but `fix4-suite-port-senderpath.log` carry an `env-record:` header that states the
by-construction count: 0 `HERMES_*` variables, under a clean `env -i` shell with
`PATH` and `HOME` set. `fix4-inherited-env.log` lists 40 `HERMES_*` variable
names only; it is not evidence of a separate inherited-environment run,
so the clean-environment runs with their recorded headers remain the
acceptance gate. The tests write under TMPDIR, in pytest tmp dirs and in
plain `mkdtemp` homes that the tests remove before exit. The one write
outside TMPDIR is the gateway adapter-guard cache:
`.pytest-cache/gw-adapter-guard-<fingerprint>` and its lock file, left in the
tested tree because that tree's `tests/gateway/conftest.py` keys the cache
on the working directory (git-ignored there). HOME is the real home in
those runs and is guarded by the test-tree home-IO guard.

- G2C six suites (emitter, run-approvals page, run control digest,
  dashboard password login, local viewer events turn, launchd refresh
  reporting), each separately AND all six in one process: identical counts
  on the port merge tree AND on the proof tree produced by `git apply
  --3way` on the pristine base: 37 passed 2 skipped + 52 + 13 + 25 + 32 + 3
  = 162 passed, 2 skipped (combined runs, fix round 4: port tree
  `162 passed, 2 skipped in 8.19s`, proof tree `162 passed, 2 skipped in
  10.39s`). The 2 skips are the sender-flock tests: the sibling
  sender path became env-driven (`G2C_TEST_SENDER_PATH`) in fix round 1,
  and by default it points at a nonexistent path, so those two tests skip
  cleanly instead of failing (round 0 ran them because the sibling worktree
  existed on this machine). Import probe: 13 G2C-touched modules imported
  from each tree (asserted to resolve INSIDE the tree, not the installed
  checkout) - both trees.
- Relevant v1.0.0 batches over the touched modules (session prompt hooks /
  prompt hooks scope / shared session controls / api authority runs +
  controls + api server runs + approval choice; session authority + cancel
  settlement + events submit + canonical wire contracts x2 + native
  admission metadata + edit; web server + boot handshake + surface +
  dashboard auth gate + loopback login; gateway launchd runtime + admission
  readers + lazy dashboard + restart interrupt notice):
  port AND pristine base identical, all rc 0: 98 passed; 31 passed 1
  skipped; 240 passed; 29 passed 6 skipped. The port introduces zero
  failures against the pristine base.
- Check script: static PASS (exit 0) on the proof tree AND on the port
  tree with the real pinned tree (no env override); `git write-tree` on the
  freshly applied proof tree equals the pin
  `5af6ead83fe4ed76904c5c636a957c26494ea2c9`; sidecar sha256 equality
  verified with `shasum -a 256 -c` run from inside each kit directory
  (the sidecars carry bare file names). 21/21 unittest cases green in this
  repo (`python3 -m unittest tests.test_check_g2c_run_alerts_v100`),
  including the blank-padded-count matrix (padded space/tab values pass
  and scan beyond the trimmed count; interior whitespace, blank-only and
  blank-padded zero / leading-zero / 16+ digit values refuse without
  scanning, and the FAIL line reports the original value). The follow-up
  re-ran the full proof set on the new bytes (the `kitfix-*` logs in
  `scratch-proof/`).
- Full log set + counts: run-folder `scratch-proof/` (`fix4-*` logs for
  fix round 4, `fix3-*` logs for fix round 3, `fix2-*` logs for fix round 2,
  round-0
  `suite-*`/`proof-suite-*` and fix-round-1 `fix1-*` logs for comparison,
  `counts.txt`, `interpreter-note.md`, and the round-2 scrub scanner
  `scrub-scan.sh`). Fix round 2 re-ran this section's checks; fix round 3
  re-ran the apply, static check, unittest, discover, dash scan, ruff and
  shasum checks, and the six G2C suites were re-run in review round 4.
  Fix round 4 re-ran the full set again on the round-4 bytes (the
  `fix4-*` logs); it also changed the round-3 suite-log claim above: the
  fix-round-4 suite logs record the process environment explicitly.

## Privacy (fix rounds 1-4)

The g2h repo is public. Every operator-identifying literal is now banned
from the entire branch history (verified with
`git log -p origin/main..HEAD | grep ...` for the literal families: zero
hits). The kit's own ported test source now uses:

- `TEST_BLOCK_URL = "https://webapp.example.invalid"` (was a real tailnet
  hostname; `.invalid` is the RFC 2606 reserved TLD, so the config-block
  test cannot accidentally reach a real network),
- `SENDER_PATH = Path(os.environ.get("G2C_TEST_SENDER_PATH", "/nonexistent/runalerts/sender.py"))`
  - environment-driven with a clean skip when absent
  (`pytest.skip("sender not present (set G2C_TEST_SENDER_PATH)")`), so
  operators who reproduce the flock interleavings can opt in by env: point
  `G2C_TEST_SENDER_PATH` at this repo's own `runalerts/sender.py` (a
  g2h-repo file the kit never touches; byte-identical to `origin/main`),
  after verifying its bytes with `shasum -a 256 runalerts/sender.py` =
  `bce636d6affa8baaa4a2e1e4235e13f3185a6d0c6d4ac8dbf15b2220747eae5b`
  (recorded 9 Dec 2026; with that sender the round-2 emitter-suite run
  was 39 passed).
- `long_home = "/var/lib/trial-home/homes/deep-tree-aux/root/profiles/trialprofile"`
  (66 chars, preserves both shape properties the tests exercise: `len > 64`
  and a `profiles/<name>` tail so `served_profile_name` derives
  `trialprofile`).
- Fix round 2 additionally removed the personal first name from the emitter
  module docstring (now "the operator") and replaced the old fixture-home
  label above (the `trial-home` / `trialprofile` form, same two shape
  properties).
- Fix round 4 removed the remaining review-identity tags from the ported
  test source and kit prose (review-finding tags, docstring prefixes and a
  record-allowlist tag became "review finding PN" / "the review's
  addition" wording) and renamed the multi-profile test fixture names to
  the neutral examples `alpha`, `beta` and `gamma`. The check script's
  shipped defaults became neutral placeholders (default profile list
  `alpha,beta,gamma`; default ledger `$HOME/.g2c/alerts.jsonl`) that the
  operator overrides at proof time; the unittests prove the line matches
  with the overrides in place. Names already present on `origin/main` in
  files this branch edits were left untouched (they are pre-existing main
  content, not branch additions).

## Known notes for review

- Fix round 1 genericised the three operator-machine literals the kit had
  ported verbatim from the old kit's test source (the accepted v0.23.2
  kit bytes carried them): the tailnet test hostname, the sender sibling
  path and the length-only fixture path. See "Privacy" above for exactly
  what replaced them. The v0.23.2 reference copy under `hermes-kit/v0.23.2/`
  was genericised the same way - its README records both the ORIGINAL
  sha256s of the historical bytes and the scrubbed-reference sha256s, and
  states that the copy is a reference, not byte-identical.
- Fix round 2 finished the scrub before any push: the emitter docstring
  name and the old fixture-home label were replaced (terms above), and all
  three sidecars were rewritten with bare file names so
  `shasum -a 256 -c` works from inside each kit directory (the exact
  command is documented per directory). The v0.23.2 check script's tree
  pin was re-verified as the tree the shipped (scrubbed) v0.23.2 patch
  produces on `ae2a81cc` (apply + `git write-tree` on a fresh detached
  worktree; the README says the pin belongs to those bytes), and this
  script's pin moved to the round-2 port tree. Review round 2 also asked
  for two script hardenings, both in with unittests: mis-typed or
  mis-ordered arguments now print usage and exit 2 (NIT-3), and the
  route-body call search is bounded at the next column-0 `def` so a
  limiter-shaped call in some later function cannot satisfy the
  route-body ordering check (NIT-1).
- The `dashboard_auth/routes.py` ordering is now checked by call order
  inside the route body (fix round 1), replacing the round-0 def-statement
  line-order comparison: the route body's refusal call must precede the
  G2C limiter call.
- The emitter's `start_once` now fails closed on a config read failure:
  one warning line (`run-alerts emitter: config read refused, emitter
  off: <ExceptionType>`), no task, and the `_started` guard NOT consumed -
  "the webapp never fails to start over the emitter" now also holds when
  `load_config` itself raises (covered by
  `test_start_once_config_failure_fails_closed`).
- The kit's own webapp test fake needed two additive port-fixes to speak
  the v1.0.0 projection: `_project` no longer leaks the sqlite `rowid`
  column into the record kwargs, and the fake table gained the
  `intent` / `owner_epoch` columns. No validator was weakened; no feature
  field dropped.
- Known limitation, stated for review: the run-approvals page listing is
  exercised against the kit's fake admission table, not a real v1.0.0
  RuntimeStore sqlite on a temp dir. A real-store test was skipped this
  round (budget: would need a seeded real admissions store + live
  authority fixture; the store EDGE the page calls is pinned by the check
  script's two greps and the fake's shape was verified in round 0 against
  the real `intent`/`owner_epoch` schema).
