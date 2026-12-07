#!/bin/bash
# macOS Health Check 2.0.0-rc.1 — MIT; see LICENSE.
# Read-only system inspection; Bash 3.2 compatible. Never run with sudo.
set -u
set -o pipefail
export LC_ALL=C
VERSION=2.0.0-rc.1
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
# shellcheck source=lib/metrics.sh
source "$ROOT/lib/metrics.sh" || exit 1
SAMPLE=3; LIMIT=10; DEEP=0; UPDATES=0; EXPORT=0; REPORT_DIR=; COLOR=auto; STRICT=0
WARN=0; CRIT=0; UNKNOWN=0; NOTES=(); CORES=; ROWS=; USE_COLOR=0
usage() { cat <<'HELP'
macOS Health Check — read-only diagnostics
Usage: ./macos_health_check.sh [options]
  --sample SECONDS     CPU interval, 1–30 (default 3)
  --top COUNT          Number of ranked processes, 1–50 (default 10)
  --deep, --verbose    Add battery hardware, APFS, listeners, security details,
                       disk I/O, crash report names and read-only storage audit
  --updates            Query Apple's software update catalog (network, may be slow)
  --export             Save complete plain-text report under ./reports
  --report-dir DIR     Save report in specified directory (implies --export)
  --no-color           Disable ANSI colors (also automatic when redirected/exported)
  --strict             Exit 2 for warnings, 3 for critical, 4 for unknown checks
                       (critical > warning > unknown); default 0 on completion
  --version            Print version
  -h, --help           Print help
HELP
}
err() { printf 'Error: %s\n' "$*" >&2; }
section() { if (( USE_COLOR )); then printf '\n\033[1;36m%s\033[0m\n' "$*"; else printf '\n%s\n' "$*"; fi; }
line() { printf '%s\n' "$*"; }
# Only evaluated checks contribute to the summary. Observations and skips do not.
finding() { local level=$1 message=$2 code=0; case $level in WARNING) WARN=$((WARN+1));code=33;; CRITICAL) CRIT=$((CRIT+1));code=31;; UNKNOWN) UNKNOWN=$((UNKNOWN+1));code=90;; OK) code=32;; INFO) code=36;; esac
  if (( USE_COLOR )); then printf '\033[%sm[%s]\033[0m %s\n' "$code" "$level" "$message"; else printf '[%s] %s\n' "$level" "$message"; fi
  case $level in WARNING|CRITICAL|UNKNOWN) NOTES+=("[$level] $message");; esac
}
# Do not conceal errors with invented values. Optional failures remain explicit.
show() { local label=$1 value; shift; if value=$("$@" 2>/dev/null) && [[ -n $value ]]; then printf '%s:\n%s\n' "$label" "$value"; else finding UNKNOWN "$label unavailable"; fi; }
# Optional slow commands: a best-effort alarm on the launched process. No sudo.
bounded() { local seconds=$1; shift; if [[ -x /usr/bin/perl ]]; then /usr/bin/perl -e 'alarm shift; exec @ARGV or die "exec: $!"' "$seconds" "$@"; else "$@"; fi; }
system_info() {
  section '01 System information'
  show 'macOS version' sw_vers -productVersion; show 'Build' sw_vers -buildVersion
  show 'Model identifier' sysctl -n hw.model; show 'Architecture (current execution)' uname -m
  show 'CPU model' sysctl -n machdep.cpu.brand_string
  show 'Physical cores' sysctl -n hw.physicalcpu
  CORES=$(sysctl -n hw.logicalcpu 2>/dev/null) || CORES=
  if is_uint "$CORES" && (( CORES>0 )); then line "Logical cores: $CORES"; else CORES=; finding UNKNOWN 'Logical core count unavailable'; fi
  local p e ram
  p=$(sysctl -n hw.perflevel0.physicalcpu 2>/dev/null) || p=
  e=$(sysctl -n hw.perflevel1.physicalcpu 2>/dev/null) || e=
  if is_uint "$p" && is_uint "$e"; then line "CPU performance levels (0 / 1): $p / $e physical cores"; fi
  ram=$(sysctl -n hw.memsize 2>/dev/null) || ram=
  if is_uint "$ram" && (( ram>0 )); then line "Installed RAM: $(awk -v b="$ram" 'BEGIN{printf "%.2f GiB",b/1073741824}')"; else finding UNKNOWN 'Installed RAM unavailable'; fi
  show 'Uptime (raw)' uptime
}
cpu_check() {
  section '02 CPU and system load'
  local raw vals u s i busy loads a b c ratio
  if raw=$(uptime 2>/dev/null) && loads=$(printf '%s\n' "$raw" | load_values); then
    read -r a b c <<< "$loads"; line "Load averages (1m / 5m / 15m): $a / $b / $c"
    if [[ -n $CORES ]]; then ratio=$(load_ratio "$a" "$CORES"); line "1m load / logical cores: $ratio% (not CPU utilization)"
      if awk -v a="$a" -v b="$b" -v c="$CORES" 'BEGIN{exit !(a>c && b>c)}'; then finding WARNING '1m and 5m load exceed logical core count; check workload and repeat the sample.'; fi
    fi
  else finding UNKNOWN 'Load averages unavailable'; fi
  line "Sampling CPU with top (requested interval ${SAMPLE}s)..."
  if raw=$(top -l 2 -s "$SAMPLE" -n "$LIMIT" -o cpu -stats pid,cpu,command 2>/dev/null) && raw=$(printf '%s\n' "$raw" | last_top) && vals=$(printf '%s\n' "$raw" | cpu_values); then
    read -r u s i <<< "$vals"; busy=$(awk -v i="$i" 'BEGIN{printf "%.1f",100-i}')
    line "CPU busy: $busy% (user $u%, system $s%, idle $i%)"
    if awk -v b="$busy" 'BEGIN{exit !(b>=90)}'; then finding WARNING 'CPU was at least 90% busy during one interval; repeat under comparable workload.'; else finding OK 'Sampled CPU busy below 90% (one interval only).'; fi
    line 'Sampled top processes (per logical CPU; names may be shortened by top):'
    printf '%s\n' "$raw" | awk '/^[[:space:]]*PID[[:space:]]+/{on=1} on && NF{print}'
  else finding UNKNOWN 'Interval CPU sample failed; no CPU utilization estimate substituted'; fi
}
memory_check() {
  section '03 Memory and swap'
  local raw value label
  value=$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null) || value=
  label=$(pressure_label "$value")
  case $label in NORMAL) finding OK 'Kernel memory pressure: normal';; WARNING) finding WARNING 'Kernel memory pressure: warning; check Activity Monitor and reduce workload if persistent.';; CRITICAL) finding CRITICAL 'Kernel memory pressure: critical; save work and reduce memory-intensive activity.';; *) finding UNKNOWN 'Kernel memory pressure level unavailable or unrecognized';; esac
  if raw=$(vm_stat 2>/dev/null) && value=$(printf '%s\n' "$raw" | vm_values); then line "$value"; else finding UNKNOWN 'Virtual memory page statistics unavailable'; fi
  show 'Swap usage (kernel report)' sysctl -n vm.swapusage
  line 'Free pages are not all reclaimable memory; RSS may include shared pages.'
}
storage_check() {
  section '04 Storage and SSD'
  local vol=/ raw values total used avail pct
  [[ ! -d /System/Volumes/Data ]] || vol=/System/Volumes/Data
  if raw=$(df -Pk "$vol" 2>/dev/null) && values=$(printf '%s\n' "$raw" | df_values); then
    read -r total used avail pct <<< "$values"
    line "Filesystem: $vol"; line "Capacity: $(kib_human "$total") | Used: $(kib_human "$used") | Available: $(kib_human "$avail") | df utilization: $pct%"
    if (( avail < 5*1048576 || pct>=95 )); then finding CRITICAL 'Filesystem available space below 5 GiB or df utilization at least 95%; inspect storage and free space safely.'
    elif (( avail < 20*1048576 || pct>=85 )); then finding WARNING 'Filesystem available space below 20 GiB or df utilization at least 85%; review storage.'
    else finding OK 'Filesystem above configured free-space threshold.'; fi
  else finding UNKNOWN 'Writable filesystem capacity unavailable'; fi
  line 'APFS volumes share capacity; df percentages are not physical SSD occupancy or reclaimable space.'
  if (( DEEP )); then
    show 'Internal disks' diskutil list internal
    show 'APFS containers (do not sum volume sizes)' diskutil apfs list
    local disks d smart
    if disks=$(diskutil list internal physical 2>/dev/null); then
      disks=$(printf '%s\n' "$disks" | awk '/^\/dev\/disk[0-9]+ /{print $1}')
      if [[ -n $disks ]]; then while IFS= read -r d; do
        if raw=$(diskutil info "$d" 2>/dev/null); then smart=$(printf '%s\n' "$raw" | awk '/SMART Status:/{sub(/^.*SMART Status:[[:space:]]*/,"");print;exit}'); case $smart in Verified) finding INFO "$d SMART: Verified (not a comprehensive hardware test)";; Failing|Failed) finding CRITICAL "$d SMART: $smart; back up important data and seek service.";; *) finding UNKNOWN "$d SMART unavailable or unsupported";; esac; else finding UNKNOWN "$d SMART query failed"; fi
      done <<< "$disks"; else finding UNKNOWN 'No internal physical disk identifiers found'; fi
    else finding UNKNOWN 'Internal physical disk list unavailable'; fi
    show 'Disk I/O (first row may be since boot; second is interval)' iostat -d -w 1 -c 2
  fi
}
rank_rows() { local key=$1 label=$2; line "$label"; printf '%s\n' "$ROWS" | sort -t $'\t' -k"$key","$key"nr | awk -F '\t' -v n="$LIMIT" 'NR<=n && NF>=8{printf "  PID %-7s UID %-6s CPU %6s%% RSS %8.1f MiB age %10.0fs CPUtime %10.2fs %s\n",$1,$2,$3,$4/1024,$5,$6,$8}'; }
process_check() {
  section '05 Process intelligence'
  local raw count zombies groups uid
  if raw=$(ps -Aww -o pid=,uid=,%cpu=,rss=,etime=,time=,stat=,comm= 2>/dev/null) && ROWS=$(printf '%s\n' "$raw" | process_rows) && [[ -n $ROWS ]]; then
    count=$(printf '%s\n' "$ROWS" | awk 'END{print NR}'); line "Parsed processes: $count (snapshot; processes can change)"
    line 'ps CPU is a decaying estimate, not the top interval above. RSS is not footprint.'
    rank_rows 3 'Highest estimated CPU:'; rank_rows 4 'Largest RSS:'; rank_rows 6 'Highest accumulated CPU time:'; rank_rows 5 'Longest elapsed process age:'
    line 'Idle-looking processes (estimated CPU <0.5%, RSS >=512 MiB; not a fault):'
    printf '%s\n' "$ROWS" | sort -t $'\t' -k4,4nr | awk -F '\t' -v n="$LIMIT" '$3<0.5 && $4>=524288 {if(++c<=n)printf "  PID %s | %.1f MiB | %s\n",$1,$4/1024,$8} END{if(!c)print "  None observed"}'
    line 'Executable instance counts (not application bundle grouping):'
    printf '%s\n' "$ROWS" | awk -F '\t' '{a[$8]++}END{for(k in a)printf "%d\t%s\n",a[k],k}' | sort -nr | awk -v n="$LIMIT" 'NR<=n'
    uid=$(id -u); line 'Ownership categories (counts only, not system vs application identity):'
    printf '%s\n' "$ROWS" | awk -F '\t' -v uid="$uid" '{if($2==0)r++;else if($2==uid)u++;else o++}END{printf "  root: %d | current UID: %d | other UIDs: %d\n",r,u,o}'
    zombies=$(printf '%s\n' "$ROWS" | awk -F '\t' '$7~/^Z/{print "  PID " $1 " " $8}')
    if [[ -n $zombies ]]; then finding WARNING 'Zombie processes observed; inspect their parents if persistent.'; line "$zombies"; else finding OK 'No zombies in parsed process snapshot.'; fi
  else ROWS=; finding UNKNOWN 'Process snapshot unavailable'; fi
}
services_check() {
  section '06 System services and Spotlight'
  local proc matches raw
  if [[ -n $ROWS ]]; then
    for proc in launchd kernel_task logd WindowServer loginwindow launchservicesd runningboardd; do
      matches=$(printf '%s\n' "$ROWS" | awk -F '\t' -v p="$proc" '{n=$8;sub(/^.*\//,"",n);if(n==p)printf "PID %s: %s%% estimated CPU; ",$1,$3}')
      if [[ -n $matches ]]; then line "$proc: $matches"; else line "$proc: not observed in snapshot"; fi
    done
    line 'Spotlight-related processes (presence or CPU does not prove rebuild progress):'
    printf '%s\n' "$ROWS" | awk -F '\t' '{n=$8;sub(/^.*\//,"",n);if(n~/^(mds|mds_stores|mdworker|mdworker_shared|mdsync)$/){printf "  %s PID %s: %s%%\n",n,$1,$3;c++}}END{if(!c)print "  None observed"}'
  else finding UNKNOWN 'Service process observations unavailable'; fi
  show 'Spotlight indexing configuration' mdutil -a -s
}
backup_check() {
  section '07 Time Machine'
  local raw state
  if raw=$(tmutil status 2>/dev/null) && state=$(printf '%s\n' "$raw" | backup_state); then line "Backup activity: $state"; else finding UNKNOWN 'Time Machine running state unavailable'; fi
  if (( DEEP )); then show 'Local snapshots (not necessarily reclaimable)' tmutil listlocalsnapshots /; fi
}
power_check() {
  section '08 Power and thermal'
  show 'Power source and battery charge (if present)' pmset -g batt
  show 'Thermal notifications (not a temperature sensor)' pmset -g therm
  if (( DEEP )); then
    local raw details
    if raw=$(bounded 45 system_profiler SPPowerDataType 2>/dev/null); then
      details=$(printf '%s\n' "$raw" | awk '/Cycle Count:|Condition:|Maximum Capacity:|State of Charge|Charging:|Fully Charged:/{print}')
      if [[ -n $details ]]; then line "$details"; else line 'Battery health fields not reported (desktop or unavailable).'; fi
    else finding UNKNOWN 'Battery hardware information unavailable'; fi
  fi
}
network_check() {
  section '09 Network observations'
  local raw count
  if raw=$(netstat -an -p tcp 2>/dev/null); then
    if printf '%s\n' "$raw" | grep -Eq '(^Active Internet|^Proto|^tcp)'; then count=$(printf '%s\n' "$raw" | awk '$1~/^tcp/ && $NF=="ESTABLISHED"{n++}END{print n+0}'); line "Established TCP connections: $count"; else finding UNKNOWN 'Unrecognized TCP table'; fi
  else finding UNKNOWN 'TCP connection table unavailable'; fi
  line 'Connection count does not measure connectivity, latency or internet speed.'
  if (( DEEP )); then
    show 'Network interface names' ifconfig -l
    # lsof returns 1 for no matches OR errors; never infer absence on failure.
    show 'Visible TCP listeners (may be restricted to current user)' lsof -nP -iTCP -sTCP:LISTEN
  fi
}
security_check() {
  section '10 Security and software updates'
  if (( DEEP )); then show 'FileVault' fdesetup status; show 'System Integrity Protection' csrutil status; show 'Gatekeeper' spctl --status; else line 'Security configuration details skipped (use --deep).'; fi
  if (( UPDATES )); then
    local raw n
    line 'Querying software update catalog; this may contact Apple.'
    if raw=$(bounded 120 softwareupdate -l 2>&1) && n=$(printf '%s\n' "$raw" | update_state); then
      line "Available catalog entries: $n"; if (( n>0 )); then finding INFO 'Review updates in System Settings; no updates installed.'; printf '%s\n' "$raw" | awk '/^[[:space:]]*\*[[:space:]]+Label:/{print}'; fi
    else finding UNKNOWN 'Software update query failed or returned unrecognized output'; fi
  else line 'Update catalog skipped (use --updates).'; fi
}
extra_check() {
  section '11 Storage hotspots and crash reports'
  if (( DEEP )); then
    if ! /bin/bash "$ROOT/storage_audit.sh"; then finding UNKNOWN 'Storage audit incomplete (some paths unreadable or scan failed)'; fi
    line 'Recent diagnostic filenames (not a crash-frequency diagnosis):'
    local d
    for d in "$HOME/Library/Logs/DiagnosticReports" /Library/Logs/DiagnosticReports; do
      if [[ -d $d && -r $d && -x $d ]]; then
        if ! find "$d" -maxdepth 1 -type f -mtime -7 -print 2>/dev/null | awk 'NR<=20{print}'; then finding UNKNOWN "Diagnostic report scan incomplete: $d"; fi
      else line "Not present or not readable: $d"; fi
    done
  else line 'Folder sizes and crash report names skipped (use --deep).'; fi
}
report() {
  line "macOS Health Check $VERSION"; line "Generated: $(date '+%Y-%m-%d %H:%M:%S %z')"; line 'Read-only observations; not a hardware certification. No sudo, deletion or process termination.'
  system_info; cpu_check; memory_check; storage_check; process_check; services_check; backup_check; power_check; network_check; security_check; extra_check
  section '12 Findings and recommendations'
  line "Critical: $CRIT | Warnings: $WARN | Unknown checks: $UNKNOWN"
  if (( CRIT )); then line 'Overall: CRITICAL findings'; elif (( WARN )); then line 'Overall: WARNING findings'; elif (( UNKNOWN )); then line 'Overall: INCOMPLETE — no warnings in completed checks'; else line 'Overall: no warnings in evaluated checks'; fi
  local note
  if (( WARN+CRIT+UNKNOWN )); then for note in "${NOTES[@]}"; do line "  $note"; done; fi
  line 'Skipped optional checks are not included in the counts. Repeat observations before attributing causes.'
  line 'Health check complete.'
  if (( STRICT )); then if (( CRIT )); then return 3; elif (( WARN )); then return 2; elif (( UNKNOWN )); then return 4; fi; fi
  return 0
}
main() {
  while (( $# )); do case $1 in
    -h|--help) usage; return 0;; --version) line "$VERSION"; return 0;;
    --sample|--top) local opt=$1; shift; if (( $#==0 )) || ! [[ $1 =~ ^[1-9][0-9]?$ ]]; then err "$opt requires a positive integer"; return 1; fi
      if [[ $opt == --sample ]]; then SAMPLE=$1; (( SAMPLE<=30 )) || { err 'Sample must be 1–30'; return 1; }; else LIMIT=$1; (( LIMIT<=50 )) || { err 'Top must be 1–50'; return 1; }; fi;;
    --deep|--verbose) DEEP=1;; --updates) UPDATES=1;; --export) EXPORT=1;; --no-color) COLOR=never;; --strict) STRICT=1;;
    --report-dir) shift; if (( $#==0 )) || [[ -z $1 || $1 == -* ]]; then err 'Missing report directory'; return 1; fi; REPORT_DIR=$1; EXPORT=1;;
    *) err "Unknown option: $1"; return 1;; esac; shift; done
  if [[ $(uname -s) != Darwin ]]; then err 'macOS only (Darwin required)'; return 1; fi
  if (( EUID==0 )); then err 'Run as your normal user, not root'; return 1; fi
  if [[ -t 1 && $COLOR == auto && -z ${NO_COLOR+x} && ${TERM:-dumb} != dumb ]] && (( ! EXPORT )); then USE_COLOR=1; fi
  if (( EXPORT )); then export_report; else report; fi
}
export_report() {
  umask 077
  local file stamp statuses
  [[ -n $REPORT_DIR ]] || REPORT_DIR="$PWD/reports"
  mkdir -p -- "$REPORT_DIR" || { err 'Cannot create report directory'; return 1; }
  stamp=$(date +%Y%m%d_%H%M%S)
  file=$(mktemp "$REPORT_DIR/health_report_${stamp}_XXXXXX") || { err 'Cannot create private report'; return 1; }
  # The conditional prevents an inherited errexit from discarding strict status.
  if report | tee "$file"; then statuses=("${PIPESTATUS[@]}"); else statuses=("${PIPESTATUS[@]}"); fi
  if (( statuses[1]!=0 )); then err "Export incomplete: $file"; return 1; fi
  printf 'Report saved to: %s\n' "$file" >&2; return "${statuses[0]}"
}
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
