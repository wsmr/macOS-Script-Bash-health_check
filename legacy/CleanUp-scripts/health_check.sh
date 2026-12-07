#!/bin/bash
# Enhanced macOS System Health Check Script
# Comprehensive system monitoring with performance insights
# Usage: ./health_check.sh [--verbose] [--export]

# Colors and formatting
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
PURPLE='\033[0;35m'
NC='\033[0m'
BOLD='\033[1m'

# Configuration
VERBOSE=false
EXPORT_FILE=""
TOP_PROCESSES=8

# Parse arguments
for arg in "$@"; do
    case $arg in
        --verbose) VERBOSE=true ;;
        --export) EXPORT_FILE="health_report_$(date +%Y%m%d_%H%M%S).txt" ;;
        --help) echo "Usage: $0 [--verbose] [--export]"; exit 0 ;;
    esac
done

# Output function
output() {
    echo -e "$1"
    if [[ -n "$EXPORT_FILE" ]]; then
        echo -e "$1" | sed 's/\x1B\[[0-9;]*[JKmsu]//g' >> "$EXPORT_FILE"
    fi
}

# Header
output "${BOLD}${CYAN}🖥️  macOS System Health Report${NC}"
output "Generated: $(date '+%Y-%m-%d %H:%M:%S')"
output "Host: $(hostname)"
output "User: $(whoami)"
output "======================================================="

# 1. System Overview
output "\n${BOLD}${BLUE}📊 System Overview${NC}"
output "macOS:     $(sw_vers -productVersion 2>/dev/null || echo 'Unknown')"
output "Build:     $(sw_vers -buildVersion 2>/dev/null || echo 'Unknown')"

# Uptime - simplified
uptime_raw=$(uptime 2>/dev/null || echo "unknown")
output "Uptime:    $uptime_raw"

# CPU info
cpu_info=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo "Unknown CPU")
cpu_cores=$(sysctl -n hw.ncpu 2>/dev/null || echo "Unknown")
output "CPU:       $cpu_info ($cpu_cores cores)"

# Memory
memory_bytes=$(sysctl -n hw.memsize 2>/dev/null || echo "0")
if [[ "$memory_bytes" -gt 0 ]]; then
    memory_gb=$((memory_bytes / 1024 / 1024 / 1024))
    output "Memory:    ${memory_gb} GB"
else
    output "Memory:    Unknown"
fi

# Disk space
disk_info=$(df -h / 2>/dev/null | tail -1 | awk '{print $4 " free of " $2 " (" $5 " used)"}' || echo "Unknown")
output "Disk:      $disk_info"

# 2. CPU Status
output "\n${BOLD}${YELLOW}🔥 CPU & Load${NC}"
if command -v top >/dev/null 2>&1; then
    cpu_line=$(top -l 1 2>/dev/null | grep "CPU usage" || echo "CPU usage: unknown")
    output "$cpu_line"
fi

load_line=$(uptime 2>/dev/null | grep -o "load average.*" || echo "load average: unknown")
output "Load: $load_line"

# 3. Memory Status  
output "\n${BOLD}${YELLOW}💾 Memory Status${NC}"
if command -v vm_stat >/dev/null 2>&1; then
    vm_output=$(vm_stat 2>/dev/null)
    if [[ -n "$vm_output" ]]; then
        pages_free=$(echo "$vm_output" | grep "Pages free" | awk '{print $3}' | tr -d '.')
        if [[ -n "$pages_free" && "$pages_free" -gt 0 ]]; then
            free_mb=$((pages_free * 4096 / 1024 / 1024))
            output "Free Memory: ${free_mb} MB"
        fi
        echo "$vm_output" | head -5 | tail -4
    fi
fi

# 4. Top CPU Processes
output "\n${BOLD}${YELLOW}🚀 Top CPU Processes${NC}"
if command -v ps >/dev/null 2>&1; then
    ps aux 2>/dev/null | head -1
    ps aux 2>/dev/null | sort -rn -k3 | head -$TOP_PROCESSES | while read line; do
        echo "$line"
    done
fi

# 5. Top Memory Processes
output "\n${BOLD}${YELLOW}🧠 Top Memory Processes${NC}"
if command -v ps >/dev/null 2>&1; then
    ps aux 2>/dev/null | head -1
    ps aux 2>/dev/null | sort -rn -k4 | head -$TOP_PROCESSES | while read line; do
        echo "$line"
    done
fi

# 6. Process Health
output "\n${BOLD}${RED}🔍 Process Health${NC}"
if command -v ps >/dev/null 2>&1; then
    zombie_count=$(ps ax -o stat 2>/dev/null | grep -c Z 2>/dev/null || echo "0")
    if [[ "$zombie_count" -gt 0 ]]; then
        output "${RED}💀 Found $zombie_count zombie process(es)${NC}"
    else
        output "${GREEN}✅ No zombie processes${NC}"
    fi

    total_processes=$(ps ax 2>/dev/null | wc -l | tr -d ' ')
    output "Total processes: $total_processes"
fi

# 7. Application Summary
output "\n${BOLD}${BLUE}📱 Process Summary${NC}"
if command -v ps >/dev/null 2>&1; then
    ps ax -o comm 2>/dev/null | sed 's/.*\///' | sort | uniq -c | sort -rn | head -10
fi

# 8. Network Status
output "\n${BOLD}${GREEN}🌐 Network Status${NC}"
if command -v netstat >/dev/null 2>&1; then
    established=$(netstat -an 2>/dev/null | grep ESTABLISHED | wc -l | tr -d ' ')
    output "Active connections: $established"
fi

if command -v lsof >/dev/null 2>&1 && [[ "$VERBOSE" == true ]]; then
    output "Top listening services:"
    lsof -iTCP -sTCP:LISTEN -nP 2>/dev/null | head -10 | tail -9
fi

# 9. Disk Usage
output "\n${BOLD}${BLUE}💿 Storage${NC}"
df -h 2>/dev/null | grep -E '^/dev/' | while read line; do
    usage=$(echo "$line" | awk '{print $5}' | tr -d '%')
    if [[ "$usage" -gt 85 ]]; then
        output "${RED}⚠️  $line${NC}"
    else
        output "$line"
    fi
done

# 10. System Health Summary
output "\n${BOLD}${GREEN}🏥 Health Summary${NC}"

# Check if we can get battery info
if command -v pmset >/dev/null 2>&1; then
    battery_info=$(pmset -g batt 2>/dev/null | grep -E "([0-9]+\%.*)" | head -1)
    if [[ -n "$battery_info" ]]; then
        output "Battery: $battery_info"
    fi
fi

# Simple uptime check
if command -v uptime >/dev/null 2>&1; then
    uptime_line=$(uptime 2>/dev/null)
    if echo "$uptime_line" | grep -q "day"; then
        days=$(echo "$uptime_line" | grep -o "[0-9]* day" | awk '{print $1}')
        if [[ "$days" -gt 30 ]]; then
            output "${YELLOW}⚠️  System has been up for $days days (consider restart)${NC}"
        else
            output "${GREEN}✅ Uptime: $days days${NC}"
        fi
    else
        output "${GREEN}✅ Recently restarted${NC}"
    fi
fi

# Check for high load
if [[ -n "$cpu_cores" ]] && [[ "$cpu_cores" != "Unknown" ]]; then
    load_1min=$(uptime 2>/dev/null | awk -F'load averages: ' '{print $2}' | awk '{print $1}' || echo "0")
    load_int=${load_1min%.*}
    if [[ "$load_int" -gt "$cpu_cores" ]] 2>/dev/null; then
        output "${RED}⚠️  High system load detected${NC}"
    else
        output "${GREEN}✅ Normal system load${NC}"
    fi
fi

# Final
output "\n======================================================="
output "${GREEN}✅ Health check complete${NC}"

if [[ -n "$EXPORT_FILE" ]]; then
    output "${CYAN}📄 Report saved to: $EXPORT_FILE${NC}"
fi

output "${CYAN}💡 Use --verbose for detailed info, --export to save${NC}"