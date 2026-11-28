# Demo video — Tavern Board

File: `demo-video.mp4` — 1280×720, 30 fps, H.264, **2:17 (137 s)**, 1.40 MB.
No audio narration; title cards + on-screen text (English).
Source frames (PNG + HTML) in `demo-frames/`; the gnoweb pages were fetched
live from onyx.testnets.gno.land on 28 Nov 2026 and are kept under
`demo-frames/gnoweb/` (HTML + CSS as served). Built 28 Nov 2026 from the
executed live demo flow (VERIFICATION.md §3) — no new on-chain transactions
were made for the video.

## Scenes (timestamps)

| t | Scene | Source |
|---|---|---|
| 0:00–0:08 | Title — Tavern Board, GNOT escrow, Gno.land Onyx testnet | — |
| 0:08–0:26 | Live board home page (gnoweb): 2 posted, 0 open, 1 done, 1 cancelled, 0 GNOT escrowed, 5 paid, 2 refunded, 7 deposited; block height 1,461,179 | Fetched live 28 Nov 2026 |
| 0:26–0:44 | PostTask: gnokey command + tx `YEMu2GWU…` (height 1,460,691), task #1, 5 GNOT escrowed | VERIFICATION.md §3.3 |
| 0:44–1:00 | ClaimTask + SubmitProof: txs `XvKf5ocT…`, `qcI/5Ye7…` (heights 1,460,697 / 1,460,700) | VERIFICATION.md §3.3 |
| 1:00–1:16 | Live task #1 page (gnoweb): Status DONE, 5 GNOT, proof link, "escrow was paid to the worker" | Fetched live 28 Nov 2026 |
| 1:16–1:34 | Approve: tx `EXg6uYKO…` (height 1,460,703); worker balance 5,000,000 → 9,977,300 ugnot | VERIFICATION.md §3.3–3.4 |
| 1:34–1:52 | Live task #2 page (gnoweb): Status CANCELLED, 2 GNOT, "escrow was refunded in full"; cancel tx `YOf3Uy8l…` | Fetched live 28 Nov 2026; VERIFICATION.md §3.3 |
| 1:52–2:07 | Live stats page (gnoweb): conservation invariant — locked 0 + paid 5,000,000 + refunded 2,000,000 = deposited 7,000,000; "Invariant holds: PASS" | Fetched live 28 Nov 2026 |
| 2:07–2:17 | Close: realm link, repo link, "testnet GNOT only" | — |

## Honest limitations

- The video re-presents the demo flow executed earlier the same day; it is not
  a continuous screen recording of the transactions being sent.
- The gnoweb screenshots are the live pages as served (CSS downloaded from the
  same host so they render identically offline); no content was altered.
- The realm's demo tasks are closed (1 DONE, 1 CANCELLED) — that is the
  expected end state of the demo, not a live open board.
- Nothing was uploaded or posted; the video is for user review only.
