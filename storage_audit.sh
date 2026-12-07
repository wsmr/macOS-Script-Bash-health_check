#!/bin/bash
# Read-only targeted storage inventory. No deletion or sudo.
set -u
set -o pipefail
export LC_ALL=C
case ${1:-} in -h|--help) printf '%s\n' 'Usage: ./storage_audit.sh (read-only; selected home/developer folders)'; exit 0;; '') ;; *) printf '%s\n' 'Unknown argument' >&2; exit 1;; esac
if [[ $(uname -s) != Darwin || $EUID == 0 ]]; then printf '%s\n' 'Run on macOS as a normal user.' >&2; exit 1; fi
printf '%s\n' 'Storage audit: allocated KiB for selected folders (not guaranteed reclaimable).' 'Paths may overlap with other reports; no totals are added. No files are deleted.'
paths=("$HOME/Downloads" "$HOME/Movies" "$HOME/Pictures" "$HOME/.Trash" "$HOME/Library/Caches" "$HOME/Library/Logs" "$HOME/Library/Developer/Xcode/DerivedData" "$HOME/Library/Developer/Xcode/Archives" "$HOME/Library/Developer/CoreSimulator/Devices" "$HOME/.android/avd" "$HOME/.npm/_cacache" "$HOME/.gradle/caches" "$HOME/.m2/repository" "$HOME/.cache/pip" "$HOME/Library/Application Support/MobileSync/Backup" "$HOME/Library/Containers/com.docker.docker")
failed=0; rows=
for p in "${paths[@]}"; do
  if [[ ! -e $p ]]; then
    printf 'Not found or inaccessible: %s\n' "$p"
    continue
  fi
  if raw=$(du -skx "$p" 2>/dev/null) && [[ $raw =~ ^[0-9]+[[:space:]] ]]; then
    size=${raw%%[[:space:]]*}; rows+="$size"$'\t'"$p"$'\n'
  else printf 'UNKNOWN (scan failed or incomplete): %s\n' "$p"; failed=1; fi
done
printf '%s\n' 'Largest measured targets:'
if [[ -n $rows ]]; then printf '%s' "$rows" | sort -nr | awk -F '\t' '{printf "%10.2f GiB | %s\n",$1/1048576,$2}'; else printf '%s\n' 'No measured targets.'; fi
printf '%s\n' 'Archives, simulators, Docker data and backups can contain valuable data. Review manually.'
exit "$failed"
