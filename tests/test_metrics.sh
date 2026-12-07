#!/bin/bash
set -eu
set -o pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
source lib/metrics.sh
n=0
assert_eq() { if [[ $1 != "$2" ]]; then printf 'FAIL %s\nExpected: %s\nActual: %s\n' "$3" "$2" "$1" >&2; exit 1; fi; n=$((n+1)); }
assert_fail() { if "$@" >/dev/null 2>&1; then printf 'FAIL expected failure: %s\n' "$*" >&2; exit 1; fi; n=$((n+1)); }
assert_eq "$(pressure_label 1)" NORMAL pressure-normal
assert_eq "$(pressure_label 2)" WARNING pressure-warning
assert_eq "$(pressure_label 4)" CRITICAL pressure-critical
assert_eq "$(pressure_label '')" UNKNOWN pressure-missing
assert_eq "$(pressure_label 7)" UNKNOWN pressure-unrecognized
assert_eq "$(load_ratio 2.4 8)" 30.0 load-ratio
assert_eq "$(load_ratio 12.28 8)" 153.5 load-ratio-high
assert_fail load_ratio 2 0
assert_eq "$(printf '12:00 up 14 days, 2 users, load averages: 2.40 2.10 1.80\n' | load_values)" '2.40 2.10 1.80' load
assert_eq "$(printf 'Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages free: 131072.\nPages occupied by compressor: 65536.\n' | vm_values)" $'Page size: 16384 bytes\nPages free: 2048.00 MiB\nPages occupied by compressor: 1024.00 MiB' apple-silicon-pages
assert_eq "$(printf 'Mach Virtual Memory Statistics: (page size of 4096 bytes)\nPages free: 131072.\n' | vm_values)" $'Page size: 4096 bytes\nPages free: 512.00 MiB' intel-pages
assert_eq "$(printf 'Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages free: 0.\n' | vm_values)" $'Page size: 16384 bytes\nPages free: 0.00 MiB' zero-pages
assert_eq "$(printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/disk3s5 500000000 300000000 120000000 72%% /System/Volumes/Data\n' | df_values)" '500000000 300000000 120000000 72' apfs-df
assert_eq "$(printf 'Processes: 100 total\nCPU usage: 0.0%% user, 0.0%% sys, 100.0%% idle\nPID CPU COMMAND\n1 0 launchd\nProcesses: 101 total\nCPU usage: 18.0%% user, 7.0%% sys, 75.0%% idle\nPID CPU COMMAND\n12 150.2 FastScripts Script Runner\n' | last_top | cpu_values)" '18.0 7.0 75.0' last-sample
assert_eq "$(printf '123 501 150.2 1048576 2-03:04:05 123:45.67 S /Applications/FastScripts Script Runner\n' | process_rows)" $'123\t501\t150.2\t1048576\t183845.00\t7425.67\tS\t/Applications/FastScripts Script Runner' process-spaces-time
assert_eq "$(printf '1 0 0.0 1024 00:00 0:00.00 Z launchd\n' | process_rows)" $'1\t0\t0.0\t1024\t0.00\t0.00\tZ\tlaunchd' process-zero
assert_eq "$(printf 'Backup session status:\n{\n Running = 1;\n}\n' | backup_state)" Running backup-running
assert_eq "$(printf ' Running = 0;\n' | backup_state)" 'Not running' backup-idle
assert_eq "$(printf 'No new software available.\n' | update_state)" 0 updates-empty
assert_eq "$(printf '* Label: macOS Test\n Title: Test\n* Label: Other\n' | update_state)" 2 updates-two
for parser in last_top cpu_values load_values vm_values df_values backup_state update_state; do assert_fail "$parser" <<< 'permission denied'; done
assert_fail last_top <<< 'Processes: 1 total'
assert_fail cpu_values <<< 'CPU usage: 90% user, 90% sys, 90% idle'
assert_eq "$(kib_human 1048576)" '1.00 GiB' unit
# Confirm argument handling independent of operating system.
assert_eq "$(/bin/bash macos_health_check.sh --version)" 2.0.0-rc.1 version
for arg in 0 31 01 abc; do assert_fail /bin/bash macos_health_check.sh --sample "$arg"; done
assert_fail /bin/bash macos_health_check.sh --top 51
assert_fail /bin/bash macos_health_check.sh --report-dir
assert_fail /bin/bash macos_health_check.sh --nonexistent
printf 'PASS: %s parser and CLI assertions\n' "$n"
