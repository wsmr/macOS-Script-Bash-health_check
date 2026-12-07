#!/bin/bash
# Pure parsing helpers; locale must be C. Bash 3.2 + POSIX awk.
# shellcheck shell=bash
is_uint() { [[ $1 =~ ^[0-9]+$ ]]; }
is_number() { [[ $1 =~ ^[0-9]+([.][0-9]+)?$ ]]; }
kib_human() { awk -v n="$1" 'BEGIN {if(n>=1048576) printf "%.2f GiB",n/1048576; else printf "%.2f MiB",n/1024}'; }
# Output only the second (or later) sample, never the first.
last_top() { awk '/^Processes:/ {n++; block=""} n {block=block $0 "\n"} END {if(n<2) exit 1; printf "%s",block}'; }
cpu_values() { awk '/^CPU usage:/ {u=$3;s=$5;i=$7; sub(/%$/, "",u);sub(/%$/, "",s);sub(/%$/, "",i); if(u~/^[0-9]+([.][0-9]+)?$/ && s~/^[0-9]+([.][0-9]+)?$/ && i~/^[0-9]+([.][0-9]+)?$/ && u+0<=100 && s+0<=100 && i+0<=100 && u+s+i>=99 && u+s+i<=101) {print u,s,i;ok=1}} END{if(!ok)exit 1}'; }
load_values() { awk -F 'load averages?:[[:space:]]*' 'NF==2 {n=split($2,a,/[[:space:]]+/); if(n>=3 && a[1]~/^[0-9]+([.][0-9]+)?$/ && a[2]~/^[0-9]+([.][0-9]+)?$/ && a[3]~/^[0-9]+([.][0-9]+)?$/){print a[1],a[2],a[3];ok=1}} END{if(!ok)exit 1}'; }
load_ratio() { awk -v n="$1" -v c="$2" 'BEGIN {if(c<=0)exit 1;printf "%.1f",100*n/c}'; }
pressure_label() { case "$1" in 1) echo NORMAL;; 2) echo WARNING;; 4) echo CRITICAL;; *) echo UNKNOWN;; esac; }
# vm_stat header is authoritative; missing categories remain absent.
vm_values() { awk '
/^[Mm]ach Virtual Memory Statistics/ {for(i=1;i<=NF;i++)if($i=="of" && $(i+1)~/^[0-9]+$/) p=$(i+1)}
/^Pages (free|active|inactive|speculative|wired down|occupied by compressor):/ || /^File-backed pages:/ {
  split($0,a,":"); v=a[2];gsub(/[[:space:].]/,"",v);if(v~/^[0-9]+$/){name[++n]=a[1];count[n]=v}}
END{if(p<=0 || !n)exit 1;printf "Page size: %d bytes\n",p;for(i=1;i<=n;i++)printf "%s: %.2f MiB\n",name[i],count[i]*p/1048576}'; }
# df -Pk row: available is a filesystem measurement, not container reclaimable space.
df_values() { awk 'NR==2 {p=$5;sub(/%$/,"",p); if($2~/^[0-9]+$/ && $2>0 && $3~/^[0-9]+$/ && $4~/^[0-9]+$/ && p~/^[0-9]+$/ && p+0<=100){print $2,$3,$4,p;ok=1}} END{if(!ok)exit 1}'; }
# ps input: pid uid %cpu rss etime time stat comm (no header).
# Output numeric keys + full remaining command in tab-separated rows.
process_rows() { awk 'function seconds(s, a,b,n,d){d=0;if(index(s,"-")){split(s,b,"-");d=b[1];s=b[2]}n=split(s,a,":");if(n==3)return d*86400+a[1]*3600+a[2]*60+a[3];if(n==2)return d*86400+a[1]*60+a[2];return d*86400+s}
$1~/^[0-9]+$/ && $2~/^[0-9]+$/ && $3~/^[0-9]+([.][0-9]+)?$/ && $4~/^[0-9]+$/ && $5~/^[0-9:.-]+$/ && $6~/^[0-9:.-]+$/ && NF>=8 {cmd=$0;for(i=1;i<=7;i++)sub(/^[[:space:]]*[^[:space:]]+/,"",cmd);sub(/^[[:space:]]+/,"",cmd);gsub(/[[:cntrl:]]/,"?",cmd);printf "%s\t%s\t%s\t%s\t%.2f\t%.2f\t%s\t%s\n",$1,$2,$3,$4,seconds($5),seconds($6),$7,cmd}'; }
backup_state() { awk '/^[[:space:]]*Running[[:space:]]*=/ {v=$3;gsub(/[;" ]/,"",v);if(v=="1")s="Running";else if(v=="0")s="Not running"} END{if(s=="")exit 1;print s}'; }
# A successful command alone is not proof of an empty update list.
update_state() { awk '/^[[:space:]]*\*[[:space:]]+Label:/{n++} /No new software available\.?[[:space:]]*$/{none=1} END{if(n)print n;else if(none)print 0;else exit 1}'; }
