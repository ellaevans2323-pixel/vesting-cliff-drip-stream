#!/usr/bin/env bash
# examples/lifecycle_demo.sh
#
# Full lifecycle: deploy → create stream → wait cliff → claim → cancel
# Usage: ./examples/lifecycle_demo.sh <sponsor-key-name> <recipient-address> <token-address>
#
# Prerequisites:
#   stellar keys generate default --network testnet --fund
#   VESTING_CONTRACT must be set, or this script will deploy a fresh one.

set -euo pipefail

SPONSOR="${1:?Usage: $0 <sponsor-key> <recipient-address> <token-address>}"
RECIPIENT="${2:?}"
TOKEN="${3:?}"
NETWORK="${NETWORK:-testnet}"
RATE="${RATE:-10}"
CLIFF_DURATION="${CLIFF_DURATION:-100}"     # ledgers
TOTAL_DURATION="${TOTAL_DURATION:-200}"     # ledgers

# ── Deploy if no contract set ─────────────────────────────────────────────────
if [[ -z "${VESTING_CONTRACT:-}" ]]; then
  echo "==> Building and deploying contract..."
  make build
  WASM=$(ls target/wasm32-unknown-unknown/release/vesting_cliff_drip_stream.wasm)
  VESTING_CONTRACT=$(stellar contract deploy \
    --wasm "$WASM" \
    --source "$SPONSOR" \
    --network "$NETWORK")
  echo "Deployed: $VESTING_CONTRACT"
fi

echo "Contract : $VESTING_CONTRACT"
echo "Sponsor  : $SPONSOR"
echo "Recipient: $RECIPIENT"
echo "Token    : $TOKEN"
echo ""

# ── Create stream ─────────────────────────────────────────────────────────────
echo "==> create_vesting_stream"
stellar contract invoke \
  --id "$VESTING_CONTRACT" \
  --source "$SPONSOR" \
  --network "$NETWORK" \
  -- create_vesting_stream \
  --sponsor "$SPONSOR" \
  --recipient "$RECIPIENT" \
  --token "$TOKEN" \
  --rate "$RATE" \
  --cliff_duration "$CLIFF_DURATION" \
  --total_duration "$TOTAL_DURATION"

# ── Show schedule ─────────────────────────────────────────────────────────────
echo "==> get_schedule"
stellar contract invoke \
  --id "$VESTING_CONTRACT" \
  --source "$SPONSOR" \
  --network "$NETWORK" \
  -- get_schedule \
  --recipient "$RECIPIENT"

# ── Wait for cliff ────────────────────────────────────────────────────────────
echo ""
echo "==> Waiting for cliff ($CLIFF_DURATION ledgers ≈ ~$((CLIFF_DURATION * 5)) seconds on testnet)..."
echo "    Monitor: https://stellar.expert/explorer/testnet/account/$RECIPIENT"
echo "    Press Enter once the cliff ledger has passed, or wait for auto-poll."

POLL_INTERVAL=30
while true; do
  CLIFF_PASSED=$(stellar contract invoke \
    --id "$VESTING_CONTRACT" \
    --source "$SPONSOR" \
    --network "$NETWORK" \
    -- is_cliff_passed \
    --recipient "$RECIPIENT" 2>/dev/null || echo "false")
  if [[ "$CLIFF_PASSED" == *"true"* ]]; then
    echo "Cliff passed!"
    break
  fi
  echo "  cliff not yet reached, retrying in ${POLL_INTERVAL}s..."
  sleep "$POLL_INTERVAL"
done

# ── Claimable amount ──────────────────────────────────────────────────────────
echo "==> claimable_amount"
stellar contract invoke \
  --id "$VESTING_CONTRACT" \
  --source "$SPONSOR" \
  --network "$NETWORK" \
  -- claimable_amount \
  --recipient "$RECIPIENT"

# ── Claim ─────────────────────────────────────────────────────────────────────
echo "==> claim_vested"
stellar contract invoke \
  --id "$VESTING_CONTRACT" \
  --source "$RECIPIENT" \
  --network "$NETWORK" \
  -- claim_vested \
  --recipient "$RECIPIENT"

# ── Cancel remaining stream ───────────────────────────────────────────────────
echo "==> cancel_stream (sponsor reclaims remainder)"
stellar contract invoke \
  --id "$VESTING_CONTRACT" \
  --source "$SPONSOR" \
  --network "$NETWORK" \
  -- cancel_stream \
  --sponsor "$SPONSOR" \
  --recipient "$RECIPIENT"

echo ""
echo "==> Lifecycle complete."
