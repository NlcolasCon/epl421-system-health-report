#!/usr/bin/env bash
# Generate submission fixtures on this machine; re-running replaces generated fixtures.
set -euo pipefail
cd -- "$(dirname -- "$0")"
[[ -f healthreport.sh && -f healthreport.conf ]] || { echo 'Missing healthreport.sh or healthreport.conf' >&2; exit 1; }

# Do not delete existing samples without making the intent explicit.
if [[ -e sample-snapshots || -e sample-summary.txt ]]; then
    echo 'Existing sample-snapshots/ or sample-summary.txt detected.' >&2
    echo 'To regenerate: rm -rf sample-snapshots sample-summary.txt' >&2
    exit 1
fi
mkdir -p sample-snapshots/{normal,warning,invalid-config,na,mixed}

# 1. Real collection and summarization.
bash ./healthreport.sh collect --config healthreport.conf --output sample-snapshots/normal >/dev/null
base=$(find sample-snapshots/normal -maxdepth 1 -type f -name 'snapshot-*.tsv' -print -quit)
[[ -n "$base" && -f "$base" ]] || { echo 'Normal collection generated no snapshot' >&2; exit 1; }
bash ./healthreport.sh summarize --input sample-snapshots/normal --output sample-snapshots/normal/summary.txt >/dev/null

# 2. Real WARNING snapshot with a modified threshold.
sed 's/^MEMORY_WARN=80$/MEMORY_WARN=0/' healthreport.conf > sample-snapshots/warning/low.conf
bash ./healthreport.sh collect --config sample-snapshots/warning/low.conf --output sample-snapshots/warning >/dev/null

# 3. Invalid configuration fixture (must be rejected when tested).
cp healthreport.conf sample-snapshots/invalid-config/invalid.conf
printf '\nUNKNOWN_PARAMETER=123\n' >> sample-snapshots/invalid-config/invalid.conf

# 4. Synthetic valid NA/NOT_CONFIGURED snapshot based on a real observation.
awk -F '\t' 'BEGIN {OFS="\t"} $1=="swap_total_kib"{$2="0"} $1=="swap_free_kib"{$2="0"} $1=="swap_used_percent"{$2="NA"} $1=="swap_status"{$2="NOT_CONFIGURED"} {print}' "$base" > sample-snapshots/na/snapshot-na.tsv
bash ./healthreport.sh summarize --input sample-snapshots/na --output sample-snapshots/na/summary.txt >/dev/null

# 5. A valid and a malformed snapshot to demonstrate skipping invalid files.
cp -- "$base" sample-snapshots/mixed/snapshot-good.tsv
awk 'NR==8 {print $0 "\tEXTRA"; next} {print}' "$base" > sample-snapshots/mixed/snapshot-malformed.tsv
bash ./healthreport.sh summarize --input sample-snapshots/mixed --output sample-summary.txt >/dev/null 2>sample-snapshots/mixed/rejection.log

printf 'Created sample-snapshots/ and sample-summary.txt successfully.\n'
