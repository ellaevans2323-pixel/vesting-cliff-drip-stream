#!/usr/bin/env bash
# examples/batch_create.sh
#
# Batch-create vesting streams for multiple recipients from a CSV file.
#
# CSV format (no header):
#   recipient_address,rate,cliff_duration,total_duration
#
# Usage:
#   VESTING_CONTRACT=<id> TOKEN=<C...> ./examples/batch_create.sh <sponsor-key> recipients.csv
#
# Example recipients.csv:
#   GBXXX...,10,17280,172800
#   GBYYY...,20,17280,172800

set -euo pipefail

SPONSOR="${1:?Usage: $0 <sponsor-key> <recipients.csv>}"
CSV="${2:?}"
NETWORK="${NETWORK:-testnet}"
TOKEN="${TOKEN:?TOKEN env var required}"
VESTING_CONTRACT="${VESTING_CONTRACT:?VESTING_CONTRACT env var required}"

if [[ ! -f "$CSV" ]]; then
  echo "Error: $CSV not found" >&2
  exit 1
fi

SUCCESS=0
FAIL=0

while IFS=',' read -r RECIPIENT RATE CLIFF_DURATION TOTAL_DURATION; do
  # skip blank lines / comments
  [[ -z "$RECIPIENT" || "$RECIPIENT" == \#* ]] && continue

  echo "==> Creating stream: recipient=$RECIPIENT rate=$RATE cliff=$CLIFF_DURATION total=$TOTAL_DURATION"
  if stellar contract invoke \
    --id "$VESTING_CONTRACT" \
    --source "$SPONSOR" \
    --network "$NETWORK" \
    -- create_vesting_stream \
    --sponsor "$SPONSOR" \
    --recipient "$RECIPIENT" \
    --token "$TOKEN" \
    --rate "$RATE" \
    --cliff_duration "$CLIFF_DURATION" \
    --total_duration "$TOTAL_DURATION"; then
    echo "    ✓ created"
    ((SUCCESS++))
  else
    echo "    ✗ failed (skipping)" >&2
    ((FAIL++))
  fi
done < "$CSV"

echo ""
echo "==> Batch complete. Success: $SUCCESS  Failed: $FAIL"
