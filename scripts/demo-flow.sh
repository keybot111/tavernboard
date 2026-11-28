#!/usr/bin/env bash
# End-to-end demo flow against the LIVE Tavern Board realm on Onyx.
# Runs the exact transactions from docs/DEMO-SCRIPT.md:
#   task 1: post (5 GNOT) -> claim -> proof -> approve  (DONE, worker paid)
#   task 2: post (2 GNOT) -> cancel                   (CANCELLED, poster refunded)
# Usage: ./scripts/demo-flow.sh
#   Requires funded keys tavern-poster and tavern-worker (faucet:
#   https://faucet.gno.land). Prints balances before/after as evidence.
#   The script is idempotent in the sense that every run posts NEW tasks;
#   task ids are read back from the realm after each PostTask.
set -euo pipefail

PKG_PATH="gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard"
REMOTE="${GNO_REMOTE:-127.0.0.1:26657}"  # local proxy -> https://rpc.onyx.testnets.gno.land:443 (see gno-rpc-proxy.py; override with GNO_REMOTE=https://rpc.onyx.testnets.gno.land:443 outside this VM)
CHAINID="onyx-1"
POSTER_KEY="tavern-poster"
WORKER_KEY="tavern-worker"
POSTER_ADDR="g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc"
WORKER_ADDR="g1lf8eme0xwh272yyax7kgcf3w43myedy90cg2rr"

export PATH="$HOME/.gno/bin:$PATH"

# Preflight: the local RPC proxy must be running (it forwards gnokey
# requests to the Onyx RPC through this VM's egress proxy).
# Start it with:  python3 "$(dirname "$0")/gno-rpc-proxy.py"  (background)
if [ "$REMOTE" = "127.0.0.1:26657" ] && ! curl -fsS -m 5 -o /dev/null -X POST "http://127.0.0.1:26657/" -H "Content-Type: application/json" -d '{"jsonrpc":"2.0","id":1,"method":"status","params":[]}' 2>/dev/null; then
  echo "ERROR: local RPC proxy is not answering at 127.0.0.1:26657."
  echo "Start it first: python3 scripts/gno-rpc-proxy.py  (leave it running in the background)"
  exit 1
fi

call() { # <key> <func> [args...]  (no -send; use callsend for payable calls)
  local key="$1"; shift
  local func="$1"; shift
  local args=()
  for a in "$@"; do args+=(-args "$a"); done
  gnokey maketx call -pkgpath "$PKG_PATH" -func "$func" "${args[@]}" \
    -gas-fee 5000ugnot -gas-wanted 5000000 \
    -chainid "$CHAINID" -remote "$REMOTE" "$key"
}

callsend() { # <key> <func> <send> [args...]  (payable call, e.g. PostTask)
  local key="$1"; shift
  local func="$1"; shift
  local send="$1"; shift
  local args=()
  for a in "$@"; do args+=(-args "$a"); done
  gnokey maketx call -pkgpath "$PKG_PATH" -func "$func" "${args[@]}" \
    -send "$send" -gas-fee 5000ugnot -gas-wanted 5000000 \
    -chainid "$CHAINID" -remote "$REMOTE" "$key"
}

balance() { # <addr>
  gnokey query bank/balances/"$1" -remote "$REMOTE" 2>/dev/null | tr -d '\n'
  echo
}

task_count() {
  gnokey query vm/qeval -remote "$REMOTE" \
    -data "$PKG_PATH.TaskCount()" 2>/dev/null | tr -d ' \n'
}

echo "== Tavern Board demo flow (Onyx) =="
echo "poster balance before: $(balance "$POSTER_ADDR")"
echo "worker balance before: $(balance "$WORKER_ADDR")"
echo

echo "-- task 1: post 5 GNOT --"
BEFORE="$(task_count)"
callsend "$POSTER_KEY" PostTask 5000000ugnot "Write a README for my realm" "One page, English, with setup steps" "0"
sleep 5
ID1="$(task_count)"
echo "task 1 id: $ID1 (was $BEFORE)"

echo "-- task 1: worker claims --"
call "$WORKER_KEY" ClaimTask "$ID1"
sleep 5

echo "-- task 1: worker submits proof --"
call "$WORKER_KEY" SubmitProof "$ID1" "Done: https://github.com/example/repo/pull/7"
sleep 5

echo "-- task 1: poster approves (escrow pays worker) --"
call "$POSTER_KEY" Approve "$ID1"
sleep 5

echo "-- task 2: post 2 GNOT --"
callsend "$POSTER_KEY" PostTask 2000000ugnot "Translate the guide" "EN to ID, short" "0"
sleep 5
ID2="$(task_count)"
echo "task 2 id: $ID2"

echo "-- task 2: poster cancels (full refund) --"
call "$POSTER_KEY" CancelTask "$ID2"
sleep 5

echo
echo "== evidence =="
echo "poster balance after:  $(balance "$POSTER_ADDR")"
echo "worker balance after:  $(balance "$WORKER_ADDR")"
echo "realm stats:"
gnokey query vm/qeval -remote "$REMOTE" -data "$PKG_PATH.Stats()" 2>/dev/null || true
echo
echo "Live URL: https://onyx.testnets.gno.land/r/g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc/tavernboard"
