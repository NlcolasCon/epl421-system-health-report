#!/usr/bin/env bash
# Validate the SAME persisted fixtures that are included with the assignment.
set -uo pipefail
cd -- "$(dirname -- "$0")" || exit 1
PASS=0; FAIL=0
ok()  { printf 'PASS: %s\n' "$1"; PASS=$((PASS+1)); }
bad() { printf 'FAIL: %s\n' "$1" >&2; FAIL=$((FAIL+1)); }

if [[ ! -d sample-snapshots/normal || ! -f sample-summary.txt ]]; then
    printf 'Run ./setup.sh first to create the submission fixtures.\n' >&2
    exit 1
fi

# 1. Normal collection fixture is valid and has the collection report.
if [[ -f sample-snapshots/normal/latest-report.txt ]] &&
   [[ $(find sample-snapshots/normal -maxdepth 1 -type f -name 'snapshot-*.tsv' | wc -l) -eq 1 ]] &&
   bash ./healthreport.sh summarize --input sample-snapshots/normal --output sample-snapshots/normal/summary.txt >/dev/null 2>&1 &&
   grep -q 'Valid snapshots: 1' sample-snapshots/normal/summary.txt; then
    ok 'normal collection + summary'
else bad 'normal collection + summary'; fi

# 2. Recorded warning fixture demonstrates WARNING in the snapshot.
warning_file=$(find sample-snapshots/warning -maxdepth 1 -type f -name 'snapshot-*.tsv' -print -quit)
if [[ -n "$warning_file" ]] &&
   grep -q $'^memory_warn\t0$' "$warning_file" &&
   grep -q $'^memory_status\tWARNING$' "$warning_file" &&
   grep -q $'^overall_status\tWARNING$' "$warning_file"; then
    ok 'low threshold generates WARNING'
else bad 'low threshold generates WARNING'; fi

# 3. Re-run the rejected configuration against the saved invalid fixture.
if ! bash ./healthreport.sh collect --config sample-snapshots/invalid-config/invalid.conf --output sample-snapshots/invalid-config/unexpected-output >/dev/null 2>&1 &&
   [[ ! -d sample-snapshots/invalid-config/unexpected-output ]]; then
    ok 'invalid configuration rejected'
else bad 'invalid configuration rejected'; fi

# 4. The persisted NA fixture is accepted with the correct N/C statistics.
if bash ./healthreport.sh summarize --input sample-snapshots/na --output sample-snapshots/na/summary.txt >/dev/null 2>&1 &&
   grep -q 'Valid snapshots: 1' sample-snapshots/na/summary.txt &&
   grep -Eq '^Swap % +0 +NA +NA +NA +0 +0 +1$' sample-snapshots/na/summary.txt; then
    ok 'NA / NOT_CONFIGURED summary'
else bad 'NA / NOT_CONFIGURED summary'; fi

# 5. Malformed fixture is rejected while the valid one remains accepted.
# Capture stderr without creating another submission file.
err=$(bash ./healthreport.sh summarize --input sample-snapshots/mixed --output sample-summary.txt 2>&1 >/dev/null)
result=$?
if [[ $result -eq 0 ]] &&
   grep -q 'Valid snapshots: 1' sample-summary.txt &&
   grep -q 'Skipped invalid files: 1' sample-summary.txt &&
   [[ "$err" == *snapshot-malformed.tsv* ]]; then
    ok 'malformed snapshot skipped'
else bad 'malformed snapshot skipped'; fi

printf '\nTOTAL: %d passed, %d failed\n' "$PASS" "$FAIL"
((FAIL == 0))
