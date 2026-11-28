#!/usr/bin/env bash
# Deploy Tavern Board to the Onyx testnet (chain-id onyx-1).
# Usage: ./scripts/deploy-onyx.sh [key-name]
#   key-name defaults to tavern-poster (the deployer; its address is the
#   realm namespace). Requires: gnokey, a funded testnet key (faucet:
#   https://faucet.gno.land).
set -euo pipefail

KEY="${1:-tavern-poster}"
DEPLOYER_ADDR="g1vcx5jucedrvyr8wr9u5y69zw5eq6u779k54stc"
PKG_PATH="gno.land/r/${DEPLOYER_ADDR}/tavernboard"
REMOTE="${GNO_REMOTE:-127.0.0.1:26657}"  # local proxy -> https://rpc.onyx.testnets.gno.land:443 (see gno-rpc-proxy.py; override with GNO_REMOTE=https://rpc.onyx.testnets.gno.land:443 outside this VM)
CHAINID="onyx-1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

export PATH="$HOME/.gno/bin:$PATH"

# Preflight: the local RPC proxy must be running (it forwards gnokey
# requests to the Onyx RPC through this VM's egress proxy).
# Start it with:  python3 "$(dirname "$0")/gno-rpc-proxy.py"  (background)
if [ "$REMOTE" = "127.0.0.1:26657" ] && ! curl -fsS -m 5 -o /dev/null -X POST "http://127.0.0.1:26657/" -H "Content-Type: application/json" -d '{"jsonrpc":"2.0","id":1,"method":"status","params":[]}' 2>/dev/null; then
  echo "ERROR: local RPC proxy is not answering at 127.0.0.1:26657."
  echo "Start it first: python3 scripts/gno-rpc-proxy.py  (leave it running in the background)"
  exit 1
fi

echo "== Tavern Board deploy to Onyx =="
echo "pkgpath:  $PKG_PATH"
echo "key:      $KEY ($DEPLOYER_ADDR)"
echo "remote:   $REMOTE"
echo

echo "-- balance check --"
gnokey query bank/balances/"$DEPLOYER_ADDR" -remote "$REMOTE"
echo

echo "-- deploy (addpkg) --"
cd "$REPO_DIR"
gnokey maketx addpkg \
  -pkgpath "$PKG_PATH" -pkgdir . \
  -gas-fee 70000ugnot -gas-wanted 65000000 \
  -chainid "$CHAINID" -remote "$REMOTE" "$KEY"

echo
echo "-- verify package is live (retries for ~1 min) --"
LIVE=0
for i in 1 2 3 4 5 6; do
  sleep 10
  if gnokey query vm/qpkgmeta_json -data "$PKG_PATH" -remote "$REMOTE" 2>/dev/null | grep -q '"status":"live"'; then
    echo "package is LIVE"
    LIVE=1
    break
  fi
  echo "attempt $i: not live yet, waiting..."
done
if [ "$LIVE" -eq 0 ]; then
  echo "WARNING: package not live after ~60s. Check status at:"
  echo "https://gpas.latest.testnets.gno.land (search for the pkgpath)"
fi
gnokey query vm/qpkgmeta_json -data "$PKG_PATH" -remote "$REMOTE" || true
echo
echo "Live URL: https://onyx.testnets.gno.land/r/${DEPLOYER_ADDR}/tavernboard"
