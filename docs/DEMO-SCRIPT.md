# Demo script — Tavern Board (1–3 min video)

Goal: prove the realm is REAL and WORKING on the Onyx testnet — a full
escrow lifecycle plus a refund path, shown in the browser and the terminal.
No slides, no mockups. Record browser + terminal (screencast), no face
needed; short English text overlays are enough.

Setup before recording:
- Two funded testnet keys: poster (`tavern-poster`) and worker (`tavern-worker`).
- Terminal 1 ready with the `gnokey` commands below (edit the task titles
  if you want).
- Browser open at https://onyx.testnets.gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard
- Check the current block height on the home page (deadlines are heights).

## Shot 1 (0:00–0:20) — The board in the browser

Show the realm home page: title, live snapshot (tasks, escrowed amount),
open tasks table. Overlay: "Tavern Board — on-chain task board with GNOT
escrow, live on Gno.land testnet (Onyx)".

## Shot 2 (0:20–0:50) — Post a task with escrow

Terminal (poster key):

```bash
gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "PostTask" -args "Write a README for my realm" \
  -args "One page, English, with setup steps" -args "0" \
  -send 5000000ugnot -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-poster
```

Refresh the browser: task #N appears, OPEN, 5 GNOT, escrowed amount
increases. Overlay: "5 GNOT escrowed on-chain".

## Shot 3 (0:50–1:20) — Claim + submit proof

Terminal (worker key):

```bash
gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "ClaimTask" -args "<id>" \
  -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-worker

gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "SubmitProof" -args "<id>" -args "Done: https://github.com/example/repo/pull/7" \
  -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-worker
```

Refresh: task shows CLAIMED, then SUBMITTED with the proof link.
Overlay: "Worker claims, submits proof".

## Shot 4 (1:20–1:45) — Approve, escrow pays out

Terminal (poster key):

```bash
gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "Approve" -args "<id>" \
  -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-poster
```

Check the worker balance before/after:

```bash
gnokey query bank/balances/g1lf8eme0xwh272yyax7kgcf3w43myedy90cg2rr -remote https://rpc.onyx.testnets.gno.land:443
```

Refresh: task DONE, "Paid out to workers" increases by 5 GNOT.
Overlay: "Poster approves — escrow pays the worker".

## Shot 5 (1:45–2:15) — Refund path (cancel)

Post a second task (poster), then cancel it:

```bash
gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "PostTask" -args "Translate the guide" -args "EN to ID, short" -args "0" \
  -send 2000000ugnot -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-poster

gnokey maketx call -pkgpath "gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard" \
  -func "CancelTask" -args "<id2>" \
  -gas-fee 2000ugnot -gas-wanted 2000000 \
  -chainid onyx-1 -remote https://rpc.onyx.testnets.gno.land:443 tavern-poster
```

Refresh: task CANCELLED, "Refunded to posters" increases.
Overlay: "Cancel refunds the poster in full — no funds lost".

## Shot 6 (2:15–2:30) — The invariant

Open the stats route (`.../tavernboard:stats`): show the accounting
table and the green "Invariant holds: PASS" line.
Overlay: "locked + paid + refunded == deposited — always".

## Shot 7 (2:30–end) — Close

Show the repo link + deployment link on screen. Overlay:
"Tavern Board — Gnome Tavern Hackathon — code: github.com/keybot111/tavernboard".

## Notes for the editor

- Keep it under 3 minutes; cut waiting time (addpkg/call confirmation
  takes a few seconds on testnet).
- If a transaction is slow, record the terminal separately and splice.
- Text overlays > voice-over; if narrating, keep it to one short
  English sentence per shot.
