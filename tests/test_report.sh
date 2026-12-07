#!/bin/bash
# Integration fixture: exercise report generation without accessing host system state.
set -eu
set -o pipefail
cd "$(dirname "$0")/.."
source ./macos_health_check.sh
export LC_ALL=C
# Simulated command outputs, not real Mac data. Functions override command names only here.
sw_vers() { case $1 in -productVersion) echo 26.7.3;; -buildVersion) echo 25EXAMPLE;; esac; }
sysctl() { case $2 in hw.model) echo Mac14,2;; machdep.cpu.brand_string) echo 'Apple M2';; hw.physicalcpu|hw.logicalcpu) echo 8;; hw.perflevel0.physicalcpu|hw.perflevel1.physicalcpu) echo 4;; hw.memsize) echo 17179869184;; kern.memorystatus_vm_pressure_level) case $SCENARIO in overload) echo 4;; unknown) return 1;; *) echo 1;; esac;; vm.swapusage) echo 'total = 2048.00M used = 256.00M free = 1792.00M';; *) return 1;; esac; }
uname() { echo arm64; }
uptime() { case $SCENARIO in overload) echo '12:00 up 14 days, 2 users, load averages: 12.28 13.31 11.34';; *) echo '12:00 up 14 days, 2 users, load averages: 2.40 2.10 1.80';; esac; }
top() { if [[ $SCENARIO == unknown ]]; then return 1; fi; cat <<'TOP'
Processes: 10 total
CPU usage: 0.0% user, 0.0% sys, 100.0% idle
PID CPU COMMAND
1 0 launchd
Processes: 10 total
TOP
case $SCENARIO in overload) echo 'CPU usage: 85.0% user, 10.0% sys, 5.0% idle';; *) echo 'CPU usage: 18.0% user, 7.0% sys, 75.0% idle';; esac
printf 'PID CPU COMMAND\n123 46.9 FastScripts Script Runner\n485 25.5 WindowServer\n'; }
vm_stat() { printf 'Mach Virtual Memory Statistics: (page size of 16384 bytes)\nPages free: 131072.\nPages active: 262144.\nPages inactive: 65536.\nPages speculative: 0.\nPages wired down: 65536.\nPages occupied by compressor: 32768.\nFile-backed pages: 65536.\n'; }
df() { printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n'; case $SCENARIO in overload) echo '/dev/disk3s5 500000000 450000000 3000000 99% /';; *) echo '/dev/disk3s5 500000000 300000000 120000000 72% /';; esac; }
ps() { cat <<'PS'
1 0 0.0 1024 14-00:00:00 0:01.00 S /sbin/launchd
123 501 46.9 150000 00:30 0:12.00 S /Applications/FastScripts Script Runner
485 88 25.5 200000 14-00:00:00 320:45.10 S /System/Library/WindowServer
1210 501 0.1 1200000 2-00:00:00 150:22.50 S /Applications/Firefox Plugin Container
PS
if [[ $SCENARIO == spotlight ]]; then echo '999 0 85.2 100000 03:00 1:00.00 S /System/Library/mds'; else echo '999 0 0.2 100000 03:00 1:00.00 S /System/Library/mds'; fi; }
id() { echo 501; }
mdutil() { printf '/:\n Indexing enabled.\n'; }
tmutil() { printf 'Backup session status:\n{\n Running = 0;\n}\n'; }
pmset() { case $2 in batt) printf "Now drawing from 'AC Power'\n";; therm) echo 'No thermal warning level has been recorded';; esac; }
netstat() { printf 'Active Internet connections\nProto Recv-Q Send-Q Local Address Foreign Address (state)\ntcp4 0 0 127.0.0.1.1111 127.0.0.1.2222 ESTABLISHED\n'; }
date() { case $1 in +%Y%m%d_%H%M%S) echo 20261207_120000;; *) echo '2026-12-07 12:00:00 +0530 (synthetic fixture)';; esac; }
# No reliance on current hardware; separate subshell per scenario to reset counters.
render() { (SCENARIO=$1; STRICT=1; report); }
assert_has() { grep -Fq -- "$2" <<< "$1" || { printf 'FAIL missing %s\n' "$2" >&2; exit 1; }; }
assert_not() { if grep -Fq -- "$2" <<< "$1"; then printf 'FAIL unexpected %s\n' "$2" >&2; exit 1; fi; }
normal=$(render normal); assert_has "$normal" 'CPU busy: 25.0%'
assert_has "$normal" 'Pages free: 2048.00 MiB'; assert_has "$normal" 'FastScripts Script Runner'; assert_has "$normal" 'Critical: 0 | Warnings: 0 | Unknown checks: 0'; assert_has "$normal" 'Health check complete.'
spotlight=$(render spotlight); assert_has "$spotlight" 'mds PID 999: 85.2%'; assert_not "$spotlight" 'rebuilding index'; assert_has "$spotlight" 'Overall: no warnings in evaluated checks'
rc=0; overload=$(render overload) || rc=$?; [[ $rc == 3 ]]; assert_has "$overload" 'Critical: 2 | Warnings: 2 | Unknown checks: 0'; assert_has "$overload" 'Overall: CRITICAL findings'
rc=0; unknown=$(render unknown) || rc=$?; [[ $rc == 4 ]]; assert_has "$unknown" 'Unknown checks: 2'; assert_has "$unknown" 'Overall: INCOMPLETE'; assert_not "$unknown" 'CPU busy:'; assert_has "$unknown" 'Health check complete.'
if [[ ${1:-} == --examples ]]; then
  for spec in normal:normal_system spotlight:spotlight_rebuilding overload:system_overload unknown:incomplete_system; do
    scenario=${spec%%:*}; name=${spec#*:}; { echo 'SYNTHETIC EXAMPLE — not a measurement from a real Mac.'; render "$scenario" || :; } > "examples/$name.txt"
  done
fi
# Check full private export, path spaces, distinct names and strict status.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
rc=0
(SCENARIO=overload; STRICT=1; REPORT_DIR="$tmp/report directory"; export_report) > "$tmp/stdout" 2> "$tmp/stderr" || rc=$?
[[ $rc == 3 ]]
files=("$tmp/report directory"/health_report_*)
[[ ${#files[@]} == 1 && -f ${files[0]} ]]
cmp "${files[0]}" "$tmp/stdout"
if [[ $(command uname -s) == Darwin ]]; then
  [[ $(stat -f '%Lp' "${files[0]}") == 600 ]]
else
  [[ $(stat -c '%a' "${files[0]}") == 600 ]]
fi
(SCENARIO=normal; REPORT_DIR="$tmp/report directory"; export_report) > /dev/null 2> /dev/null
files=("$tmp/report directory"/health_report_*)
[[ ${#files[@]} == 2 ]]
printf 'PASS: 4 end-to-end report fixture scenarios + private export assertions\n' 
