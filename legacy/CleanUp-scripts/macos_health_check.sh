#!/bin/bash
set -euo pipefail

# Colors
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'; BOLD='\033[1m'

echo -e "${BOLD}${CYAN}🖥️  macOS Health Check Report${NC}"
echo "Generated: $(date)"
echo "----------------------------------------"

# 1. System Overview with Load Averages
echo -e "${BOLD}${BLUE}📊 System Overview${NC}"
echo "macOS: $(sw_vers -productVersion)"
echo "Uptime: $(uptime | sed 's/.*up \([^,]*\), .*/\1/')"
LOAD=$(uptime | awk -F'load averages:' '{print $2}')
echo "Load Averages (1m 5m 15m):$LOAD"
CPU_COUNT=$(sysctl -n hw.ncpu)
echo "CPU Cores: $CPU_COUNT"
echo "RAM: $(sysctl -n hw.memsize | awk '{print int($1/1024/1024/1024) " GB"}')"

# Memory pressure check
MEMORY_PRESSURE=$(memory_pressure | grep "System-wide memory free percentage" | awk '{print $5}' | sed 's/%//')
if [[ $MEMORY_PRESSURE -lt 20 ]]; then
    echo -e "${RED}⚠️  Memory Pressure: ${MEMORY_PRESSURE}% free (LOW)${NC}"
elif [[ $MEMORY_PRESSURE -lt 40 ]]; then
    echo -e "${YELLOW}⚠️  Memory Pressure: ${MEMORY_PRESSURE}% free (MEDIUM)${NC}"
else
    echo -e "${GREEN}✅ Memory Pressure: ${MEMORY_PRESSURE}% free (GOOD)${NC}"
fi

echo "Disk: $(df -h / | awk 'NR==2 {print $4 " free of " $2}')"
echo

# 2. Real-time Process Snapshot (multiple samples for accuracy)
echo -e "${BOLD}${YELLOW}🔥 CPU Usage (3-second average)${NC}"
echo "Sampling processes for 3 seconds..."
# Take multiple samples to get more accurate CPU readings
ps -Ao pid,user,%cpu,%mem,comm -r > /tmp/ps1.txt
sleep 3
ps -Ao pid,user,%cpu,%mem,comm -r > /tmp/ps2.txt
echo "  PID USER              %CPU %MEM PROCESS"
head -n 11 /tmp/ps2.txt | tail -n +2
rm -f /tmp/ps1.txt /tmp/ps2.txt
echo

# 3. System Process Analysis
echo -e "${BOLD}${RED}🔍 System Process Analysis${NC}"
echo "Critical system processes and their status:"
SYSTEM_PROCS=("launchd" "kernel_task" "logd" "WindowServer" "loginwindow" "launchservicesd")
for proc in "${SYSTEM_PROCS[@]}"; do
    CPU=$(ps -Ao %cpu,comm | grep -i "$proc" | head -n1 | awk '{print $1}')
    if [[ -n "$CPU" ]]; then
        if (( $(echo "$CPU > 15" | bc -l 2>/dev/null || echo "0") )); then
            echo -e "${RED}❌ $proc: ${CPU}% CPU (HIGH)${NC}"
        elif (( $(echo "$CPU > 5" | bc -l 2>/dev/null || echo "0") )); then
            echo -e "${YELLOW}⚠️  $proc: ${CPU}% CPU (ELEVATED)${NC}"
        else
            echo -e "${GREEN}✅ $proc: ${CPU}% CPU (NORMAL)${NC}"
        fi
    else
        echo -e "${BLUE}ℹ️  $proc: Not running or not found${NC}"
    fi
done
echo

# 4. Process Categories
echo -e "${BOLD}${BLUE}📂 Process Categories${NC}"
echo "System processes (kernel/root):"
ps -Ao user,%cpu,%mem,comm | awk '$1=="root" || $1=="_windowserver" {cpu+=$2; mem+=$3; count++} END {printf "Count: %d, Total CPU: %.1f%%, Total MEM: %.1f%%\n", count, cpu, mem}'

echo "User applications:"
ps -Ao user,%cpu,%mem,comm | awk '$1!="root" && $1!="_windowserver" && $1!="nobody" {cpu+=$2; mem+=$3; count++} END {printf "Count: %d, Total CPU: %.1f%%, Total MEM: %.1f%%\n", count, cpu, mem}'
echo

# 5. Memory Analysis
echo -e "${BOLD}${YELLOW}💾 Memory Analysis${NC}"
echo "Top memory consumers:"
ps -Ao pid,user,%mem,rss,comm -m | head -n 6 | awk 'NR>1 {printf "  %-6s %-10s %5s%% %8s MB %s\n", $1, $2, $3, int($4/1024), $5}'
echo

# 6. Suspicious Activity Detection
echo -e "${BOLD}${RED}🚨 Potential Issues${NC}"

# Check for runaway processes
echo "Processes using >20% CPU:"
ps -Ao pid,user,%cpu,comm | awk '$3 > 20 {print "  High CPU: PID=" $1 " USER=" $2 " CPU=" $3 "% CMD=" $4}' || echo "  None found"

# Check for memory hogs
echo "Processes using >1GB RAM:"
ps -Ao pid,user,%mem,rss,comm | awk '$4 > 1048576 {print "  High MEM: PID=" $1 " USER=" $2 " MEM=" $3 "% RAM=" int($4/1024) "MB CMD=" $5}' || echo "  None found"

# Check for zombie processes
ZOMBIES=$(ps -axo pid,stat,comm | awk '$2 ~ /Z/ {print "PID=" $1 " CMD=" $3}')
if [[ -n "$ZOMBIES" ]]; then
    echo -e "${RED}Zombie processes found:${NC}"
    echo "$ZOMBIES"
else
    echo "Zombie processes: None"
fi

# Check for too many processes from same app
echo "Apps with many processes (>10):"
ps -Ao comm | sed 's#.*/##' | sort | uniq -c | awk '$1 > 10 {print "  " $2 ": " $1 " processes"}' || echo "  None found"
echo

# 7. Recent System Activity
echo -e "${BOLD}${BLUE}📈 System Activity Indicators${NC}"

# Check if Spotlight is indexing
if pgrep -q mds; then
    echo "📍 Spotlight indexing: Active (may cause high CPU/disk usage)"
else
    echo "📍 Spotlight indexing: Inactive"
fi

# Check backup activity
if pgrep -q backupd; then
    echo "💾 Time Machine backup: Running"
else
    echo "💾 Time Machine backup: Not running"
fi

# Check for software updates
UPDATES=$(softwareupdate -l 2>/dev/null | grep -c "recommended" || echo "0")
if [[ $UPDATES -gt 0 ]]; then
    echo "🔄 Available updates: $UPDATES"
else
    echo "🔄 Available updates: None"
fi
echo

# 8. Quick Disk Check
echo -e "${BOLD}${BLUE}💽 Storage Summary${NC}"
echo "Main disk usage:"
df -h / | awk 'NR==2 {
    used_pct = substr($5, 1, length($5)-1)
    if(used_pct > 90) color="\033[0;31m❌"
    else if(used_pct > 80) color="\033[1;33m⚠️ "
    else color="\033[0;32m✅"
    printf "%s Disk: %s used of %s (%s)\033[0m\n", color, $3, $2, $5
}'

echo "Largest user directories:"
du -sh ~/Downloads ~/Library/Caches ~/Movies ~/Pictures 2>/dev/null | sort -hr | head -n 5 | awk '{printf "  %s: %s\n", $2, $1}' || echo "  Unable to scan user directories"
echo

echo -e "${GREEN}✅ Health check complete.${NC}"
echo -e "${BLUE}💡 Tip: Run 'sudo dmesg | tail -20' to check for recent system errors${NC}"