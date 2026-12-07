# Troubleshooting

| Symptom | Explanation / action |
|---|---|
| `awk: syntax error` in old script | Old `health_check_.sh` escaped quotes within single-quoted AWK programs. Run the new root entry point, not legacy files. |
| Old output stopped after CPU table | `head` with `pipefail` can break a pipeline. New parsers consume input and expected failures are handled. |
| `lib/metrics.sh` not found | Preserve the directory structure; do not copy the main file alone. |
| `UNKNOWN` on a check | Unsupported system interface, permission denial, failed command or changed output. Inspect the source command from metrics.md. Do not interpret as zero. |
| `top` fails in VM | Try `top -l 2 -s 3 -n 10 -o cpu -stats pid,cpu,command` manually. Provide redacted output. |
| Spotlight activity high | Wait and remeasure if appropriate. Process CPU cannot establish whether a rebuild is running or how long it will take. |
| WindowServer CPU elevated | Observe workload (displays, animations, screen recording); no automatic instability diagnosis. |
| Low free memory | Examine kernel pressure, Activity Monitor, compression and swap together. |
| APFS disk totals differ from Finder | Shared storage, purgeable space, snapshots and accounting methods differ. Do not sum volume capacities. |
| Storage audit access denied | Some paths are protected; a partial scan is unknown. Avoid broad grants unless needed and understood. |
| No battery/SMART/thermal data | Many desktops, virtual machines and drives do not expose these values. Do not infer hardware is healthy. |
| Software update check slow | Optional network query; omit `--updates`. Alarm is best-effort, not a guaranteed timeout. |
| Report stopped or export failed | Check free space and permissions; run with `--no-color` and capture output. |

## Diagnose without changing settings

```bash
/bin/bash -n macos_health_check.sh
/bin/bash tests/test_metrics.sh
/bin/bash tests/test_report.sh
/bin/bash macos_health_check.sh --no-color --sample 3
```

Do not use `sudo`, `purge`, cache deletion, or force-quit system services as routine diagnostic steps. Do not share full unredacted debug traces. The `legacy` scripts are not maintained and can be dangerous.
