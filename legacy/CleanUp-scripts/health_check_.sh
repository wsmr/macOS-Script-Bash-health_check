#!/bin/bash
set -euo pipefail

# Colors
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'; BOLD='\033[1m'

echo -e "${BOLD}${CYAN}🖥️  macOS Health Check Report${NC}"
echo "Generated: $(date)"
echo "----------------------------------------"

# 1. System Info
echo -e "${BOLD}${BLUE}System Info${NC}"
echo "macOS: $(sw_vers -productVersion)"
echo "Uptime: $(uptime | sed 's/.*up \([^,]*\), .*/\1/')"
echo "CPU: $(sysctl -n machdep.cpu.brand_string)"
echo "RAM: $(sysctl -n hw.memsize | awk '{print int($1/1024/1024/1024) \" GB\"}')"
echo "Disk: $(df -h / | awk 'NR==2 {print $4 \" free of \" $2}')"
echo

# 2. CPU Hogs
echo -e "${BOLD}${YELLOW}🔥 Top CPU Processes${NC}"
ps -Ao pid,user,%cpu,%mem,comm -r | head -n 11
echo

# 3. Memory Hogs
echo -e "${BOLD}${YELLOW}💾 Top Memory Processes${NC}"
ps -Ao pid,user,%cpu,%mem,comm -m | head -n 11
echo

# 4. Combined Load Score
echo -e "${BOLD}${YELLOW}⚖️  Heaviest Processes (CPU+MEM)${NC}"
ps -Ao pid,user,%cpu,%mem,comm | awk 'NR>1 {score=$3+$4; printf "%-6s %-10s CPU:%-5s MEM:%-5s SCORE:%-5s %s\n",$1,$2,$3,$4,score,$5}' | sort -k5 -nr | head -n 10
echo

# 5. Historical CPU Time
echo -e "${BOLD}${YELLOW}⏳ Longest CPU Time Processes${NC}"
ps -Ao pid,user,time,comm | head -n 11
echo

# 6. Old Processes
echo -e "${BOLD}${YELLOW}📅 Old Running Processes${NC}"
ps -Ao pid,user,lstart,comm | head -n 11
echo

# 7. Zombies
echo -e "${BOLD}${RED}💀 Zombie Processes${NC}"
ps -axo pid,stat,comm | awk '$2 ~ /Z/ {print "Zombie: PID="$1 " CMD="$3}' || echo "None"
echo

# 8. Idle Memory Hogs
echo -e "${BOLD}${YELLOW}😴 Idle but Heavy Memory Users${NC}"
ps -Ao pid,user,%cpu,%mem,comm | awk '$3 < 0.5 && $4 > 2.0 {print $0}' | head -n 10 || echo "None"
echo

# 9. Background Services (group by app)
echo -e "${BOLD}${BLUE}📊 Processes by Application${NC}"
ps -Ao comm | sed 's#.*/##' | sort | uniq -c | sort -nr | head -n 15
echo

# 10. Disk Usage Hotspots
echo -e "${BOLD}${BLUE}💽 Largest User Folders${NC}"
du -sh ~/Downloads ~/Library/* 2>/dev/null | sort -hr | head -n 10
echo

echo -e "${GREEN}✅ Health check complete.${NC}"
