# System Health Report (Bash)

Bash tool that collects system health snapshots (CPU, memory, swap, disk, etc.) on Linux and summarizes snapshot history. Coursework for EPL421, University of Cyprus (Assignment 2). Targets Rocky Linux with GNU userland, no sudo needed.

## Files

- `healthreport.sh`: `collect` and `summarize` commands
- `healthreport.conf`: thresholds
- `setup.sh`: generates the sample fixtures and example summary
- `run-tests.sh`: runs the test cases against the fixtures
- `sample-snapshots/`, `sample-summary.txt`: saved test cases and output

## Usage

```bash
chmod +x healthreport.sh setup.sh run-tests.sh
./healthreport.sh collect --config healthreport.conf --output reports/
./healthreport.sh summarize --input reports/ --output summary.txt
```

Tests:

```bash
./setup.sh       # refuses to overwrite existing sample-snapshots/ and sample-summary.txt
./run-tests.sh
```

## Test cases

| Case | Fixture | Expected |
|---|---|---|
| Normal collection | `sample-snapshots/normal/` | valid snapshot and summary, `Valid snapshots: 1` |
| Forced warning | `sample-snapshots/warning/low.conf` | `MEMORY_WARN=0` gives `WARNING` status |
| Invalid config | `sample-snapshots/invalid-config/invalid.conf` | unknown key, `collect` fails, no snapshot |
| NA / NOT_CONFIGURED | `sample-snapshots/na/snapshot-na.tsv` | zero swap, `Swap %` valid 0, N/C 1 |
| Malformed snapshot | `sample-snapshots/mixed/` | extra column rejected, 1 skipped file |

## License

MIT
