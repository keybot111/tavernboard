# Tavern Board — Architecture

## 1. What it is

One realm, no extra packages, no external dependencies beyond the Gno
stdlib (`chain`, `chain/banker`, `chain/runtime`, `chain/runtime/unsafe`,
`strconv`, `strings`). The realm holds ugnot escrow and exposes a task
marketplace. gnoweb is the frontend — there is no separate server.

- **Realm path:** `gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard`
- **Network:** Onyx testnet (`onyx-1`)
- **Money:** native `ugnot` only (1 GNOT = 1,000,000 ugnot). No custom token.

## 2. State machine

```
              PostTask (-send)
   ┌─────────────────────────────────┐
   │ OPEN                            │
   └────┬──────────────────────┬─────┘
        │ ClaimTask            │ CancelTask (poster)
        ▼                      ▼
   ┌─────────┐           CANCELLED (refund poster)
   │ CLAIMED │
   └────┬────┘
        │ SubmitProof
        ▼
   ┌───────────┐
   │ SUBMITTED │──RejectProof──▶ CLAIMED (proof cleared)
   └────┬──────┘
        │ Approve (poster)
        ▼
      DONE (pay worker)

   Any of OPEN / CLAIMED / SUBMITTED, past Deadline:
        │ ReleaseExpired (anyone)
        ▼
     EXPIRED (refund poster)

   CLAIMED ──Unclaim (worker)──▶ OPEN
```

Terminal states: `DONE`, `CANCELLED`, `EXPIRED`. Only `OPEN`, `CLAIMED`,
`SUBMITTED` hold escrow.

## 3. State

```gno
type Task struct {
    ID          int64
    Poster      address
    Worker      address // zero address while unclaimed
    Title       string
    Description string
    Reward      int64 // ugnot, escrowed in this realm
    Deadline    int64 // block height; 0 = no deadline
    Proof       string
    Status      TaskStatus
    CreatedAt   int64 // block height at posting time
}

var (
    tasks          map[int64]*Task
    nextID         int64
    totalDeposited int64
    totalPaid      int64
    totalRefunded  int64
)
```

State is package-level realm state — it persists across transactions
automatically. `ensureInit()` lazily creates the map (a nil map would
panic on assignment).

## 4. Functions

### Crossing (state-changing)

| Function | Caller | Guard | Effect |
|---|---|---|---|
| `PostTask(cur, title, desc, deadline) int64` | any EOA | `IsUserCall()`, `OriginSend > 0`, non-empty title/desc, length caps, deadline in future | Creates OPEN task; escrow = attached amount; `totalDeposited += sent` |
| `ClaimTask(cur, id)` | anyone except poster | task OPEN | → CLAIMED, records Worker |
| `SubmitProof(cur, id, proof)` | claiming worker | task CLAIMED, proof non-empty ≤1000 chars | → SUBMITTED, stores Proof |
| `Approve(cur, id)` | poster | task SUBMITTED | → DONE; `totalPaid += reward`; then `SendCoins(realm → worker)` |
| `RejectProof(cur, id)` | poster | task SUBMITTED | → CLAIMED, Proof cleared; escrow stays locked |
| `CancelTask(cur, id)` | poster | task OPEN | → CANCELLED; `totalRefunded += reward`; then refund to poster |
| `ReleaseExpired(cur, id)` | anyone | deadline set, current height > deadline, task still holds escrow | → EXPIRED; `totalRefunded += reward`; then refund to poster |
| `Unclaim(cur, id)` | claiming worker | task CLAIMED | → OPEN, Worker cleared |

### Read-only

| Function | Notes |
|---|---|
| `GetTask(id) Task` | Returns a **copy**, never a pointer to realm state |
| `TaskCount() int64` | Number of tasks ever posted |
| `ListTasks(status, limit) []Task` | Newest first; status `-1` = all; limit capped at 100 |
| `Stats() (10× int64)` | Status counts + locked/paid/refunded/deposited |
| `Render(path) string` | gnoweb UI: `""`, `task/<id>`, `stats`, `guide` |

## 5. The conservation invariant

At every moment:

```
locked + paid + refunded == deposited
```

- `locked` (accounting) = `totalDeposited - totalPaid - totalRefunded`
- `locked` (independent) = sum of `Reward` over tasks in OPEN/CLAIMED/SUBMITTED

The `stats` Render route computes both and reports PASS/MISMATCH. The
unit tests assert the invariant after every transition in every suite
(`assertInvariant`), including a mixed-flow test that runs a paid task, a
cancelled task, an expired task and a still-open task in one flow and
checks all four totals.

## 6. Money flow

- **In:** only via `PostTask` with `-send`. The attached coins are credited
  to the realm address by the chain *before* the function runs; the realm
  reads the amount from `unsafe.OriginSend().AmountOf("ugnot")`. There is
  no amount parameter, so the escrow cannot be overstated.
- **Out:** only via `banker.NewBanker(BankerTypeRealmSend, cur).SendCoins`
  in `payCoins`, called from `Approve`, `CancelTask`, `ReleaseExpired` —
  always *after* the state change and the accounting update (CEI). `from`
  is always the realm's own address; `to` is always the worker or poster
  taken from stored state, never from a parameter.
- **No other exits:** no other function touches the banker; the banker
  value is never stored, never passed out, never handed to other code.

## 7. Threat model & mitigations

| Threat | Mitigation |
|---|---|
| Fake caller identity (address passed as a parameter) | Identity is *only* read from `cur.Previous().Address()`; no function takes an address parameter |
| Fake payment (claim a reward without sending it) | `PostTask` requires `IsUserCall()` + reads the real send envelope via `unsafe.OriginSend()`; reward = attached amount, no parameter |
| Cross-realm / script draining the send envelope | `IsUserCall()` (not `IsUser()`) excludes `maketx run` ephemeral callers that could pre-consume the envelope |
| Reentrancy / double-spend (approve twice) | Status transitions are one-way; second `Approve` panics (task no longer SUBMITTED); state + accounting update *before* `SendCoins` (CEI) |
| Funds locked forever (worker disappears) | `ReleaseExpired` lets anyone refund the poster past the deadline; tasks without a deadline can still be cancelled while OPEN; a CLAIMED task's worker can `Unclaim` |
| Poster never approves completed work | Accepted limitation of the v1 design (documented, not hidden): the poster is the judge. `RejectProof` at least forces an explicit decision, and the deadline path refunds only if the work was never submitted/approved in time. A future version could add an arbiter or auto-approve timeout. |
| Render injection (malicious title/proof breaking the page or planting links) | `sanitize()` strips `\|`, newlines, `[ ]`, backticks, `< >` from all user text before it reaches Markdown |
| Returning mutable state to callers | `GetTask`/`ListTasks` return value copies; no pointers, maps, or banker values ever leave the realm |
| Unbounded input / state bloat | Title ≤120, description ≤2000, proof ≤1000 chars; `ListTasks` capped at 100 entries |
| Denom confusion / dust attacks | Single-denom reads only (`GetCoin(addr, "ugnot")` in tests; the realm itself only ever handles `ugnot`) |
| Stale / wrong-chain deploy | Scripts pin `-chainid onyx-1` and the Onyx RPC; README states the chain explicitly |

## 8. What the Security Guide review changed

Before writing the realm, the Gno Security Guide + Effective Gno docs
were applied as a checklist (see research notes):

- Payment guard is `IsUserCall()`, not `IsUser()` (MilestoneEscrow, the
  closest prior art, uses `IsUser()` — subtly weaker; we did not copy it).
- `Render` sanitizes user text (MilestoneEscrow does *not* — we did not
  copy that either).
- No `unsafe.PreviousRealm()` / `unsafe.OriginCaller()` for auth — only
  the `cur realm` parameter.
- No realm values stored; no banker persisted.

## 9. Known limitations (honest)

1. **Poster-is-judge:** approval is at the poster's discretion; there is no
   arbiter, dispute, or auto-approve timeout in v1. Suitable for small
   micro-tasks among people who know each other, not for adversarial
   high-value work.
2. **Deadlines are block heights**, not timestamps — users must check the
   current height (shown on the home page) when posting.
3. **No partial payments / milestones** — one task, one payout. Deliberate
   v1 scope (MilestoneEscrow already covers the multi-milestone case).
4. **gnoweb is the only UI** — no custom frontend. Deliberate: it proves
   the realm is genuinely usable with zero extra infrastructure.
5. **Onyx testnet only** — no mainnet deployment (would need real GNOT).
