# Metrics and decision policy

All thresholds below are project heuristics unless explicitly identified as a kernel pressure level. They are not Apple-certified universal limits. A sample is a snapshot, not proof of persistence.

| Metric | Source / computation | Interpretation |
|---|---|---|
| Logical cores | `sysctl hw.logicalcpu` | Available logical CPUs; used for load context |
| Load | `uptime`; 1m / 5m / 15m | Average workload, not CPU utilization. Ratio = 100 × 1m load / logical cores |
| CPU utilization | second sample of `top -l 2 -s N` | User/system/idle percentages; busy = 100 − idle. First sample discarded |
| Process CPU | `top` second sample; separate `ps %cpu` estimate | Per-core basis; can exceed 100%. Two measurements may differ |
| Installed RAM | `hw.memsize / 2^30` | GiB, not available memory |
| VM page quantities | `vm_stat` count × reported page size / 2^20 | MiB; free pages, active/inactive/wired/compressor/file-backed may overlap; do not sum |
| Memory pressure | `kern.memorystatus_vm_pressure_level` | 1 normal, 2 warning, 4 critical; unsupported/unrecognized → unknown |
| Swap | `vm.swapusage` | Kernel-reported capacity and use, not by itself a pressure diagnosis |
| RSS | `ps rss / 1024` | MiB of resident memory, may include shared pages, not physical footprint |
| CPU time | Parse BSD `time` into seconds | Accumulated processor time, independent of process age |
| Elapsed age | Parse BSD `etime` into seconds | Wall-clock time since start; days supported |
| Executable groups | Exact `comm` field | Not app bundles or parent/child attribution |
| Ownership | UID 0, current UID, other | Counts only; not system/application identity |
| Disk | `df -Pk` on Data volume, falling back to `/` | KiB capacity, used, available and reported utilization. APFS volumes share container space |
| Directory inventory | `du -skx` | Allocated KiB, same filesystem; excludes unscanned targets. Clones, hard links, snapshots and permissions affect reclaimability |
| SMART | `diskutil info` internal physical disks | Verified is not proof of hardware health; unsupported is unknown |
| Spotlight | `mdutil -a -s`; matching executables | Configuration + observed activity, not indexing progress |
| Time Machine | `tmutil status` Running field | 0/1 only; unknown otherwise |
| Network | `netstat -an -p tcp` | Established TCP count, not internet health |
| Battery | `pmset -g batt`; deep `system_profiler SPPowerDataType` | Charge/source and available hardware condition fields; not a full hardware diagnosis |
| Thermal | `pmset -g therm` | Notifications, not degrees Celsius |
| Updates | Successful `softwareupdate -l` with known label/no-update syntax | Catalog entry count, not necessarily complete OS security status |

## Findings

- **OK:** evaluated metric passed the specific check (not system-wide certification).
- **INFO:** contextual observation.
- **WARNING:** sampled CPU busy ≥90%; both 1m and 5m load exceed logical core count; kernel warning pressure; filesystem available <20 GiB or df utilization ≥85% (unless critical); any zombie in parsed snapshot.
- **CRITICAL:** kernel critical memory pressure; filesystem available <5 GiB or df utilization ≥95%; explicit failing SMART status.
- **UNKNOWN:** unavailable/failed/unrecognized query. Never replace failures with zero, false, or healthy.

Idle-looking high-RSS observations use estimated CPU <0.5% and RSS ≥512 MiB, with no automatic warning. High daemon CPU and Spotlight CPU are informational. The summary aggregates actual warning/critical/unknown findings. A busy Mac with no findings is not necessarily problem-free.

References: local `man top`, `man ps`, `man vm_stat`, `man df`, `man du`, `man diskutil`, `man tmutil`, `man mdutil`, `man pmset`, `man softwareupdate`; [Apple Activity Monitor memory explanation](https://support.apple.com/guide/activity-monitor/actmntr1004/mac); [macOS top manual](https://man.freebsd.org/cgi/man.cgi?query=top&sektion=1&manpath=macOS+26.7); [XNU memory pressure definitions](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/sys/event.h).
