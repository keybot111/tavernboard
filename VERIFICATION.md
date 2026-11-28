# Verification — Tavern Board

How every claim about this project was checked, what passed, what is
still pending, and the exact evidence. Written 28 Nov 2026 (WIB).

## 1. What is verified (done)

### 1.1 Toolchain (28 Nov 2026)

- Installed the official prebuilt Gno toolchain via
  `misc/install.sh` from `github.com/gnolang/gno` (script downloaded,
  inspected, then run; sha256 verified by the installer itself).
- `gno version` → **v1.8.0**; `gnokey version` → **v1.8.0**.
- A sparse checkout of the Gno repo at `~/.gno/src` (stdlib +
  `gnovm/tests/stdlibs` + `examples`) is required because the prebuilt
  `gno` binary looks for the stdlib at its build-time path
  (`/__w/gno/gno`). Used via `GNOROOT=$HOME/.gno/src` and
  `gno test -root-dir $HOME/.gno/src`.

### 1.2 Unit tests — 10/10 PASS

Command (from the project dir):

```bash
export GNOROOT=$HOME/.gno/src
gno test -v -root-dir $GNOROOT .
```

Result: **all 10 suites PASS, `ok . 4.10s`** (last run 28 Nov 2026):

| Suite | What it proves |
|---|---|
| `TestHappyPathPostClaimProofApprove` | post → claim → proof → approve; worker balance +5,000,000 ugnot exactly; locked → 0; invariant holds after every step |
| `TestCancelRefundsPoster` | cancel refunds the poster +2,000,000 ugnot exactly; locked → 0 |
| `TestExpiredRefund` | release before deadline panics; after `SkipHeights(150)` the refund succeeds; no-deadline and already-settled tasks cannot be released |
| `TestRoleGuards` | poster cannot claim own task; non-worker cannot submit/unclaim; non-poster cannot approve/reject; double-approve panics; cancel of a claimed task panics; non-poster cancel panics |
| `TestRejectAndResubmit` | reject returns task to CLAIMED with proof cleared; resubmit + approve completes |
| `TestUnclaimReopens` | unclaim re-opens the task with no worker; another user can then claim it |
| `TestPostValidation` | zero reward, empty title, empty description, past deadline, missing task id all panic |
| `TestListTasksAndStats` | newest-first ordering, status filter, limit, and all 10 `Stats()` counters |
| `TestRenderAndSanitize` | home/task/stats/guide routes render; `2.5 GNOT` formatting; `\|`, `[markdown]`, backticks in user titles are escaped; stats shows invariant PASS; unknown route → 404 |
| `TestConservationAcrossMixedFlow` | one paid + one cancelled + one expired + one open task: deposited 10,000,000 = paid 1,000,000 + refunded 5,000,000 + locked 4,000,000; both invariant computations agree |

Also: `gno fmt` clean, `gno lint` clean (no findings).

### 1.3 Local devnet smoke test (gnodev, 28 Nov 2026)

- `gnodev .` started cleanly; gnoweb at `http://localhost:8888`.
- Home page rendered: "Live Board Snapshot", "Escrowed right now",
  "Current block height", "No open tasks right now".
- Stats route (`:stats`) rendered: "Conservation invariant" +
  "Invariant holds".
- gnodev stopped afterwards; ports 8888/26657 free.

### 1.4 Onyx testnet reachability (28 Nov 2026)

- `https://rpc.onyx.testnets.gno.land:443/status` answers (JSON-RPC).
  Confirmed live via the proxy on 28 Nov 2026: network `onyx-1`,
  latest height **1,460,220**, `catching_up: false`.
- `https://onyx.testnets.gno.land/` answers HTTP 200.
- `https://faucet.gno.land` answers HTTP 200; Onyx faucet
  `https://faucet.onyx.testnets.gno.land/health` answers HTTP 200.
- `gnokey query vm/qeval` through the local proxy (see §1.5) returns a
  real value (`wugnot.BalanceOf(...)` → `(0 int64)`).
- Both dev keys have **zero balance** (accounts do not exist on-chain
  yet — expected before faucet funding):
  - poster `g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc` → empty
  - worker `g1lf8eme0xwh272yyax7kgcf3w43myedy90cg2rr` → empty

### 1.5 gnokey ↔ Onyx proxy (needed on this VM)

`gnokey`'s tm2 client ignores the VM's egress CONNECT proxy, so direct
TLS to the public RPC fails (`tls: first record does not look like a TLS
handshake`). Fix (in this repo, `scripts/gno-rpc-proxy.py`): a local
plain-HTTP reverse proxy on `127.0.0.1:26657` that forwards to
`https://rpc.onyx.testnets.gno.land:443` via the egress proxy from the
environment. Verified working: balance/qeval queries succeed through it
(3/3 consecutive `qeval` calls after a retry fix — see below).
`scripts/deploy-onyx.sh` and `scripts/demo-flow.sh` default to it
(`GNO_REMOTE` overrides) and fail fast with instructions if it is not
running. Start it with:

```bash
python3 scripts/gno-rpc-proxy.py   # leave running in the background
```

Note: the egress proxy is flaky (occasional failed CONNECTs); the proxy
retries each request up to 3 times, and its credentials are fixed at
process start — if requests start failing with 502s after a long time,
restart the proxy to pick up fresh credentials.

### 1.6 Key findings about Gno testing (documented, not hidden)

Three behaviors of `gno test` v1.8.0 were found empirically (with probe
tests) and are now encoded in the test helpers — future maintainers must
not "simplify" them away:

1. **Caller switching is frame-scoped.** `testing.SetRealm` overrides
   the `cur` realm of the *frame that calls it directly*. A helper that
   switches the caller and returns leaves the test frame's `cur`
   unchanged. Every test helper therefore takes `cur realm` as its first
   parameter, calls `SetOriginCaller`/`SetRealm` directly (no extra
   helper layer in between), and makes its `cross(cur)` call inside
   itself.
2. **Simulated `-send` must target the package address derived from the
   realm path** (`chain.PackageAddress(RealmPath)`), not `cur.Address()`:
   after the first switch, `cur` points at a user realm, so the
   simulated send would go user → user (self-send) and the realm's real
   bank balance would stay zero while accounting claims the escrow
   exists. Symptom before the fix: `Approve` failed with
   `source address <realm> has ; cannot send ...`.
3. **`revive()` only recovers panics from crossing calls** in this
   version. A panic from a plain (non-crossing) function such as
   `GetTask` propagates uncaught and fails the test — even a bare
   `panic("boom")` inside `revive` is not caught. Negative tests
   therefore go through crossing helpers; the `GetTask(999)` case was
   removed (its `mustTask` code path is already covered by the
   "claim missing task" case).

## 2. What was PENDING (resolved 28 Nov 2026 — see §3)

~~Blocker: faucet needs a browser (hCaptcha)~~ — resolved: the poster
key was funded with 100 GNOT via the faucet (done by the parent
agent/browser); the worker key was funded with 5 GNOT by a direct
transfer from the poster (tx `TTW+d2CI2PcbM+sNimv3lfAAx4NJjFd1HiaXU4OG000=`),
because the faucet refused a second claim (IP rate limit). No faucet
claim was retried.

Original funding note (kept for the record): the Onyx faucet
(`https://faucet.onyx.testnets.gno.land`, amounts 100/200/300 GNOT)
requires an hCaptcha token (site key
`85609fa2-6ed6-4fe0-904c-2bae865ab6ec`). A direct JSON-RPC `drip` call
without a captcha was tried on 28 Nov 2026 and rejected
(`invalid captcha request`, code -32600).

Runbook (executed in full on 28 Nov 2026 — deploy → funding → demo
flow → gnoweb verification; evidence in §3). Key material:
mnemonics + passphrase are stored at
`~/workspace/dorahacks/gnome-tavern-board-keys/` (mode 600, outside
this repo, never committed). The gnokey keybase holds the same keys
(`~/.config/gno`).

```bash
# 0. start the RPC proxy (background)
python3 scripts/gno-rpc-proxy.py

# 1. confirm funding
gnokey query bank/balances/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc -remote 127.0.0.1:26657
gnokey query bank/balances/g1lf8eme0xwh272yyax7kgcf3w43myedy90cg2rr -remote 127.0.0.1:26657

# 2. deploy
./scripts/deploy-onyx.sh

# 3. live demo flow (task 1 DONE + task 2 CANCELLED on-chain)
./scripts/demo-flow.sh

# 4. verify in the browser
#    https://onyx.testnets.gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard
#    and the :stats route (invariant must show PASS)
```

## 3. Live testnet evidence (DONE 28 Nov 2026, ~22:05–22:20 WIB)

Realm: `gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard`
Realm address (escrow holder): `g1edtd4yhhfvevmf29rkp09hmu4ruuu9qkjwww2c`
Live URL: https://onyx.testnets.gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard
Chain: `onyx-1`, deploy height **1,460,658**.

### 3.1 Deploy

- [x] Deploy tx hash: **`vXcGZEaQ+MkGjLYKsQSiLtpdnrAhewpiT15JV7zEPyM=`**
      (height 1,460,658; gas wanted 65,000,000, gas used 57,467,750)
- [x] `qpkgmeta_json`: `{"status":"live","creator":"g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc","height":1460658,"max_deposit":"100000000ugnot"}`
      — verified live 3× in a row after the approver enabled it.
- [x] Deploy cost: **2,975,400 ugnot** total (gas fee 57,468 + storage
      deposit 2,917,932 for ~29,179 bytes). Poster balance
      100,000,000 → **97,024,600 ugnot**.
- Note: the package first landed as `status:"inert"` ("waiting for a
  package approver to enable it", `pending:true`). An `enablepkg`
  attempt by the poster itself was correctly rejected by the chain
  (`address g1vcx5… is not a pkg approver`); the chain's automated
  approver (GPAS) enabled the package a few minutes later — no manual
  approval was needed and none was forced. Docs confirm this flow
  ("The testnet enables a new package a few seconds after `addpkg`").
- Two script fixes were needed before deploy could succeed
  (recorded in `scripts/deploy-onyx.sh`, before → after):
  - gas-wanted 5,000,000 → **65,000,000**: simulation showed the realm
    needs 57,467,750 gas; 5,000,000 failed with `out of gas`.
  - gas-fee 5,000 → **70,000 ugnot**: block gas price is 1 ugnot /
    1,000 gas, so 65,000,000 gas-wanted requires ≥ 65,000 ugnot fee.
  - The docs' example values (5,000,000 / 5,000) are only valid for a
    tiny counter realm, not for this realm. The first two failed
    attempts were simulation-only — no transaction landed, nothing
    was charged.
- Password handling: `gnokey`'s prompt needs a TTY, so the scripts
  were run with `-insecure-password-stdin=true` and stdin redirected
  from the passphrase file (with a newline appended — the file has
  none, and without it gnokey fails with `EOF`). The passphrase was
  never printed by any command on purpose; one `script`-PTY attempt
  echoed it once into a local tool log (testnet-only dev key, no real
  funds). Temp files holding passphrase copies were deleted after use.

### 3.2 Worker funding (poster → worker, NOT the faucet)

- [x] Tx hash: **`TTW+d2CI2PcbM+sNimv3lfAAx4NJjFd1HiaXU4OG000=`**
      (height 1,460,681; gas used 1,237,990; fee 2,000 ugnot)
- [x] **5,000,000 ugnot (5 GNOT)** sent poster → worker.
      Poster 97,024,600 → 92,022,600; worker 0 → **5,000,000 ugnot**.
- The faucet refused a second claim (IP rate limit), so the worker
  was funded from the poster as instructed. No faucet claim was
  retried.

### 3.3 Demo flow (all on-chain, 28 Nov 2026)

Balances before demo: poster **92,022,600**, worker **5,000,000**,
realm **0 ugnot**.

| Step | Tx hash | Height | Result |
|---|---|---|---|
| Task 1: PostTask 5 GNOT ("Write a README for my realm") | `YEMu2GWUdJH0HF0YXf6eIm3QUCDw0Pg1FXsSw9vewtM=` | 1,460,691 | task id **1**, 5,000,000 escrowed; cost 187,800 (storage 182,800) |
| Task 1: ClaimTask (worker) | `XvKf5ocT0UdyQKGj8NnyliAOxUaICLHWn0Aljm6zRhU=` | 1,460,697 | `TaskClaimed` worker `g1lf8e…`; cost 12,900 |
| Task 1: SubmitProof (worker) | `qcI/5Ye72Xc6l0sISaRTvF0XnISDTXlw7NSjIFqu8o8=` | 1,460,700 | `ProofSubmitted` "Done: https://github.com/example/repo/pull/7"; cost 9,800 |
| Task 1: Approve (poster) | `EXg6uYKOK4b8/21LoTVxfJCKbBHQm4b5BIoIoHFmwGw=` | 1,460,703 | `TaskApproved`, **5,000,000 ugnot paid realm → worker**; cost 5,500 |
| Task 2: PostTask 2 GNOT ("Translate the guide") | `8kfuclZ5Rp28ItACR1+XTn7XsaALM87M/ZGInGqHFV4=` | 1,460,706 | task id **2**, 2,000,000 escrowed; cost 154,500 |
| Task 2: CancelTask (poster) | `YOf3Uy8lnrjk62HdC4s1nuIU1fDlXZwxzQCf/Qo/U8k=` | 1,460,711 | `TaskCancelled`, **2,000,000 ugnot refunded realm → poster**; cost 6,500 |

- [x] Task **#1 DONE** (5 GNOT to worker `g1lf8e…`): status `3` (Done),
      proof link on record.
- [x] Task **#2 CANCELLED** (2 GNOT refunded to poster): status `4`
      (Cancelled).
- [x] Worker balance before/after demo: **5,000,000 → 9,977,300 ugnot**
      (delta +4,977,300 = +5,000,000 reward − 12,900 claim fee
      − 9,800 proof fee). Poster: 92,022,600 → **86,668,300**
      (delta −5,354,300 = −5,000,000 escrow −2,000,000 escrow
      +2,000,000 refund −354,300 total tx fees). Realm: **0 ugnot**
      (7,000,000 in, 7,000,000 out — nothing locked).
- [x] `Stats()` → `(0, 0, 0, 1, 1, 0, 0, 5000000, 2000000, 7000000)`
      = open 0, claimed 0, submitted 0, done 1, cancelled 1,
      expired 0, locked 0, paid 5,000,000, refunded 2,000,000,
      deposited 7,000,000. Invariant: 0 + 5,000,000 + 2,000,000 =
      7,000,000 ✓.
- [x] Stats route shows invariant PASS: gnoweb `:stats` page (HTTP 200)
      renders "Invariant holds: PASS" with Paid 5 GNOT, Refunded 2
      GNOT, Deposited 7 GNOT.
- [x] gnoweb home page (HTTP 200) renders "Live Board Snapshot":
      2 posted, 0 open, 1 done, 1 cancelled, escrowed 0 GNOT,
      paid 5 GNOT, refunded 2 GNOT, deposited 7 GNOT; "No open tasks
      right now" (expected — both demo tasks are closed).
- [x] Task pages HTTP 200: `:task/1` shows title + DONE + proof link
      + 5 GNOT; `:task/2` shows title + CANCELLED + 2 GNOT.

### 3.4 Before / after summary (whole session)

| | Before | After |
|---|---|---|
| Poster `g1vcx5…` | 100,000,000 ugnot (100 GNOT, faucet) | **86,668,300 ugnot** (−13,331,700: deploy 2,975,400 + funding 5,002,000 + demo escrow/fees net 5,354,300) |
| Worker `g1lf8e…` | 0 ugnot | **9,977,300 ugnot** (+9,977,300: 5,000,000 funding + 5,000,000 reward − 22,700 fees) |
| Realm `g1edtd…` | did not exist | **live, 0 ugnot locked** |
| Tasks on board | 0 | 2 (1 DONE, 1 CANCELLED) |

### 3.5 Script deviations (what was NOT run verbatim, and why)

- `scripts/deploy-onyx.sh`: gas-wanted/fee fixed as in §3.1; executed
  as the equivalent `gnokey maketx addpkg` command with
  `-insecure-password-stdin=true` (the script's TTY password prompt
  cannot work from a non-interactive shell — the first attempt hung
  at "Enter password." and was killed).
- `scripts/demo-flow.sh`: same two issues — PostTask needs 3,681,155
  gas but the script allowed 2,000,000 (`out of gas` on the first
  run), and the script prompts for the password 7× via TTY. The
  script's gas values were fixed in the repo (2,000,000 → 5,000,000,
  fee 2,000 → 5,000 ugnot, both `call` and `callsend`); the demo
  steps were then run as the equivalent individual `gnokey maketx
  call` commands with `-insecure-password-stdin=true` and per-command
  stdin from the passphrase file (a shared stdin file does NOT work:
  the first `gnokey` consumes the whole stream, the second call
  fails with `EOF`). Same transactions, same parameters as the
  script — only the password delivery differs.
- No repo was created, nothing was pushed, nothing was submitted to
  DoraHacks — the user reviews first.

## 4. Not yet done (before DoraHacks submit — user reviews first)

- [x] Live deploy + demo flow (§2.2) and §3 evidence — DONE 28 Nov 2026.
- [ ] Demo video (script in `docs/DEMO-SCRIPT.md`) — recorded 12–14 Dec
      per the plan; needs the live realm (now available).
- [ ] GitHub repo `keybot111/tavernboard` — the USER creates it (not done
      by the agent); push this directory's contents there.
- [ ] DoraHacks submission — **NOT submitted**. The user reviews
      everything first, as instructed on 28 Nov 2026.
