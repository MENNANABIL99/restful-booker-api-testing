#!/usr/bin/env bash
# One command: install Newman if needed, run the collection, then summarise the result.
set -uo pipefail
cd "$(dirname "$0")"

if ! command -v node >/dev/null 2>&1; then
  echo "Node.js is required (18 or newer). Install it from https://nodejs.org and run this again."
  exit 1
fi

if [ ! -d node_modules/newman ]; then
  echo "Installing Newman (one time)..."
  npm install --no-audit --no-fund || exit 1
fi

mkdir -p reports
echo
echo "Running the collection against the live API..."
echo
npm test
NEWMAN_EXIT=$?

node summary.js
SUMMARY_EXIT=$?

if [ "$SUMMARY_EXIT" -ne 0 ]; then
  exit "$SUMMARY_EXIT"
fi
exit "$NEWMAN_EXIT"
