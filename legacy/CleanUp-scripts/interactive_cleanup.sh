#!/bin/bash

# Advanced macOS Developer Cleanup Script
# Comprehensive system cleanup with error handling and progress tracking

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# Colors and formatting
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly PURPLE='\033[0;35m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color
readonly BOLD='\033[1m'

# Global variables
TOTAL_FREED=0
CLEANUP_LOG="cleanup_$(date +%Y%m%d_%H%M%S).log"
DRY_RUN=false
VERBOSE=false

# Logging function
log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$timestamp] [$level] $message" >> "$CLEANUP_LOG"
    if [[ "$VERBOSE" == true ]]; then
        echo -e "${CYAN}[LOG]${NC} $message"
    fi
}

# Error handling
error_exit() {
    echo -e "${RED}❌ Error: $1${NC}" >&2
    log "ERROR" "$1"
    exit 1
}

# Success message
success() {
    echo -e "${GREEN}✅ $1${NC}"
    log "SUCCESS" "$1"
}

# Warning message
warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
    log "WARNING" "$1"
}

# Info message
info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
    log "INFO" "$1"
}

# Progress indicator
show_progress() {
    local current=$1
    local total=$2
    local percent=$((current * 100 / total))
    local bar_length=30
    local filled_length=$((percent * bar_length / 100))
    
    printf "\r${CYAN}Progress: [${NC}"
    printf "%*s" $filled_length | tr ' ' '█'
    printf "%*s" $((bar_length - filled_length)) | tr ' ' '░'
    printf "${CYAN}] %d%%${NC}" $percent
}

# Get human readable size
get_size() {
    local path="$1"
    if [[ -e "$path" ]]; then
        if command -v gdu >/dev/null 2>&1; then
            gdu -sh "$path" 2>/dev/null | awk '{print $1}' || echo "0B"
        else
            du -sh "$path" 2>/dev/null | awk '{print $1}' || echo "0B"
        fi
    else
        echo "0B"
    fi
}

# Convert size to bytes for calculation
size_to_bytes() {
    local size="$1"
    local number=$(echo "$size" | sed 's/[^0-9.]*//g')
    local unit=$(echo "$size" | sed 's/[0-9.]*//g' | tr '[:lower:]' '[:upper:]')
    
    case "$unit" in
        "B") echo "${number%.*}" ;;
        "K"|"KB") echo $((${number%.*} * 1024)) ;;
        "M"|"MB") echo $((${number%.*} * 1024 * 1024)) ;;
        "G"|"GB") echo $((${number%.*} * 1024 * 1024 * 1024)) ;;
        "T"|"TB") echo $((${number%.*} * 1024 * 1024 * 1024 * 1024)) ;;
        *) echo "0" ;;
    esac
}

# Enhanced confirmation function with size display
confirm_delete() {
    local path="$1"
    local description="$2"
    local force_delete="${3:-false}"
    
    # Skip if path doesn't exist
    if [[ ! -e "$path" ]]; then
        return 0
    fi
    
    local size=$(get_size "$path")
    local size_bytes=$(size_to_bytes "$size")
    
    # Skip if empty
    if [[ "$size_bytes" -eq 0 ]]; then
        return 0
    fi
    
    echo
    echo -e "${PURPLE}📂 $description${NC}"
    echo -e "   ${BOLD}Path:${NC} $path"
    echo -e "   ${BOLD}Size:${NC} $size"
    
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "   ${YELLOW}🔍 DRY RUN - Would delete${NC}"
        return 0
    fi
    
    if [[ "$force_delete" == true ]]; then
        local choice="y"
    else
        read -p "   ❓ Delete this? (y/N/a=all/s=skip all): " choice
    fi
    
    case "$choice" in
        a|A)
            force_delete=true
            ;;  # fallthrough
        y|Y)
            echo -e "   ${YELLOW}🗑  Deleting...${NC}"
            if rm -rf "$path" 2>/dev/null; then
                success "Deleted $description ($size)"
                TOTAL_FREED=$((TOTAL_FREED + size_bytes))
            else
                warning "Failed to delete $path (permission denied?)"
            fi
            ;;
        s|S)
            echo -e "   ${BLUE}⏭  Skipping all remaining...${NC}"
            return 2  # Special return code for skip all
            ;;
        *)
            echo -e "   ${BLUE}⏩ Skipped${NC}"
            ;;
    esac
}

# Check if path exists and clean it
clean_path() {
    local path="$1"
    local description="$2"
    local pattern="${3:-*}"
    local skip_all=false
    
    if [[ -d "$path" ]]; then
        local items=("$path"/$pattern)
        if [[ -e "${items[0]}" ]] || [[ "${#items[@]}" -gt 1 ]]; then
            for item in "${items[@]}"; do
                [[ ! -e "$item" ]] && continue
                confirm_delete "$item" "$description: $(basename "$item")"
                local result=$?
                if [[ $result -eq 2 ]]; then
                    skip_all=true
                    break
                fi
            done
        fi
    fi
}

# System information
show_system_info() {
    echo -e "${BOLD}${CYAN}🖥️  System Information${NC}"
    echo "----------------------------------------"
    echo "macOS Version: $(sw_vers -productVersion)"
    echo "Available RAM: $(sysctl -n hw.memsize | awk '{print int($1/1024/1024/1024) "GB"}')"
    echo "CPU: $(sysctl -n machdep.cpu.brand_string)"
    
    echo
    echo -e "${BOLD}${CYAN}💾 Disk Usage Before Cleanup${NC}"
    df -h / | head -2
    echo
}

# Main cleanup categories
cleanup_system_caches() {
    echo -e "${BOLD}${YELLOW}🧹 System Caches${NC}"
    echo "----------------------------------------"
    
    # User caches
    clean_path ~/Library/Caches "User Application Caches"
    
    # System caches (requires sudo for some)
    if [[ -w /Library/Caches ]]; then
        clean_path /Library/Caches "System Caches"
    else
        warning "Cannot access /Library/Caches - run with sudo for system-wide cleanup"
    fi
    
    # Browser caches
    clean_path ~/Library/Caches/com.google.Chrome "Chrome Cache"
    clean_path ~/Library/Caches/com.apple.Safari "Safari Cache"
    clean_path ~/Library/Caches/Firefox "Firefox Cache"
    clean_path ~/Library/Caches/com.microsoft.edgemac "Edge Cache"
}

cleanup_development_tools() {
    echo -e "${BOLD}${YELLOW}⚡ Development Tools${NC}"
    echo "----------------------------------------"
    
    # Xcode
    clean_path ~/Library/Developer/Xcode/DerivedData "Xcode DerivedData"
    clean_path ~/Library/Developer/Xcode/Archives "Xcode Archives"
    clean_path ~/Library/Developer/Xcode/Products "Xcode Products"
    clean_path ~/Library/Developer/CoreSimulator/Devices "iOS Simulators"
    
    # Android
    clean_path ~/.android/avd "Android Virtual Devices"
    clean_path ~/.android/build-cache "Android Build Cache"
    
    # Node.js & npm
    clean_path ~/.npm/_cacache "NPM Cache"
    clean_path ~/.npm/_logs "NPM Logs"
    clean_path ~/.yarn/cache "Yarn Cache"
    clean_path ~/.cache/yarn "Yarn Cache (Global)"
    
    # Package managers
    clean_path ~/.gradle/caches "Gradle Caches"
    clean_path ~/.m2/repository "Maven Repository"
    clean_path ~/.ivy2/cache "Ivy Cache"
    clean_path ~/.sbt/boot "SBT Boot"
    clean_path ~/.composer/cache "Composer Cache"
    clean_path ~/.gem/cache "Ruby Gem Cache"
    clean_path ~/.cache/pip "Python Pip Cache"
    
    # Docker
    if command -v docker >/dev/null 2>&1; then
        local docker_size=$(docker system df 2>/dev/null | tail -n +2 | awk '{sum+=$3} END {print sum "MB"}' || echo "0MB")
        if [[ "$docker_size" != "0MB" ]]; then
            echo
            echo -e "${PURPLE}🐳 Docker System${NC}"
            echo "   Size: $docker_size"
            if [[ "$DRY_RUN" != true ]]; then
                read -p "   ❓ Clean Docker system (images, containers, volumes)? (y/N): " choice
                case "$choice" in
                    y|Y)
                        echo -e "   ${YELLOW}🗑  Cleaning Docker...${NC}"
                        docker system prune -af --volumes 2>/dev/null && success "Docker cleaned"
                        ;;
                    *)
                        echo -e "   ${BLUE}⏩ Skipped Docker${NC}"
                        ;;
                esac
            fi
        fi
    fi
}

cleanup_user_data() {
    echo -e "${BOLD}${YELLOW}👤 User Data${NC}"
    echo "----------------------------------------"
    
    # Trash
    clean_path ~/.Trash "Trash Contents"
    
    # Downloads (be careful!)
    if [[ -d ~/Downloads ]] && [[ "$(ls -A ~/Downloads 2>/dev/null | wc -l)" -gt 0 ]]; then
        local downloads_size=$(get_size ~/Downloads)
        echo
        echo -e "${PURPLE}📥 Downloads Folder${NC}"
        echo "   Size: $downloads_size"
        if [[ "$DRY_RUN" != true ]]; then
            read -p "   ❓ Show Downloads contents for selective deletion? (y/N): " choice
            case "$choice" in
                y|Y)
                    echo "   📁 Downloads contents:"
                    ls -lah ~/Downloads | head -20
                    if [[ $(ls ~/Downloads | wc -l) -gt 20 ]]; then
                        echo "   ... and $(($(ls ~/Downloads | wc -l) - 20)) more files"
                    fi
                    read -p "   ❓ Delete ALL Downloads? (y/N): " delete_all
                    if [[ "$delete_all" =~ ^[Yy]$ ]]; then
                        rm -rf ~/Downloads/* && success "Downloads cleared"
                    fi
                    ;;
            esac
        fi
    fi
    
    # iOS backups
    clean_path ~/Library/Application\ Support/MobileSync/Backup "iOS Device Backups"
    
    # Time Machine local snapshots
    if command -v tmutil >/dev/null 2>&1; then
        local snapshots=$(tmutil listlocalsnapshots / 2>/dev/null | wc -l || echo 0)
        if [[ "$snapshots" -gt 0 ]]; then
            echo
            echo -e "${PURPLE}⏰ Time Machine Snapshots${NC}"
            echo "   Count: $snapshots local snapshots"
            if [[ "$DRY_RUN" != true ]]; then
                read -p "   ❓ Delete local Time Machine snapshots? (y/N): " choice
                case "$choice" in
                    y|Y)
                        echo -e "   ${YELLOW}🗑  Deleting snapshots...${NC}"
                        tmutil deletelocalsnapshots / 2>/dev/null && success "Local snapshots deleted"
                        ;;
                esac
            fi
        fi
    fi
}

cleanup_logs_and_temp() {
    echo -e "${BOLD}${YELLOW}📄 Logs and Temporary Files${NC}"
    echo "----------------------------------------"
    
    # System logs
    clean_path ~/Library/Logs "User Application Logs"
    clean_path /var/log "System Logs" "*.log"
    
    # Temporary files
    clean_path /tmp "Temporary Files"
    clean_path ~/Library/Caches/TemporaryItems "Temporary Items"
    
    # Crash reports
    clean_path ~/Library/Application\ Support/CrashReporter "Crash Reports"
    clean_path ~/Library/Logs/DiagnosticReports "Diagnostic Reports"
}

# Final summary
show_summary() {
    echo
    echo -e "${BOLD}${GREEN}🎉 Cleanup Complete!${NC}"
    echo "========================================"
    
    # Convert bytes to human readable
    local freed_gb=$((TOTAL_FREED / 1024 / 1024 / 1024))
    local freed_mb=$((TOTAL_FREED / 1024 / 1024))
    
    if [[ $freed_gb -gt 0 ]]; then
        echo "💾 Total Space Freed: ${freed_gb}GB"
    elif [[ $freed_mb -gt 0 ]]; then
        echo "💾 Total Space Freed: ${freed_mb}MB"
    else
        echo "💾 Total Space Freed: $((TOTAL_FREED / 1024))KB"
    fi
    
    echo "📝 Cleanup log saved to: $CLEANUP_LOG"
    echo
    echo -e "${BOLD}${CYAN}💾 Disk Usage After Cleanup${NC}"
    df -h / | head -2
    echo
    echo -e "${BLUE}💡 Pro Tips:${NC}"
    echo "• Run 'sudo purge' to clear RAM cache"
    echo "• Restart your Mac to complete the cleanup"
    echo "• Set up regular automated cleanups with cron"
    echo "• Use 'brew cleanup' for Homebrew packages"
}

# Help function
show_help() {
    cat << EOF
Advanced macOS Developer Cleanup Script

Usage: $0 [OPTIONS]

OPTIONS:
    -d, --dry-run       Show what would be deleted without actually deleting
    -v, --verbose       Enable verbose logging
    -h, --help         Show this help message

EXAMPLES:
    $0                 Interactive cleanup
    $0 --dry-run       Preview what would be deleted
    $0 -v              Run with verbose output

This script safely cleans:
• System and application caches
• Development tool caches (Xcode, Android, npm, etc.)
• Docker containers and images
• Log files and temporary files
• iOS device backups
• Time Machine local snapshots
EOF
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -d|--dry-run)
            DRY_RUN=true
            shift
            ;;
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            error_exit "Unknown option: $1"
            ;;
    esac
done

# Main execution
main() {
    # Ensure we're on macOS
    if [[ "$(uname)" != "Darwin" ]]; then
        error_exit "This script is designed for macOS only"
    fi
    
    # Create log file
    touch "$CLEANUP_LOG" || error_exit "Cannot create log file"
    log "INFO" "Starting cleanup session"
    
    # Header
    clear
    echo -e "${BOLD}${CYAN}"
    cat << "EOF"
╔══════════════════════════════════════════════════════════════╗
║                🚀 Advanced macOS Developer Cleanup          ║
║                     Professional Edition                     ║
╚══════════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"
    
    if [[ "$DRY_RUN" == true ]]; then
        echo -e "${YELLOW}🔍 DRY RUN MODE - No files will be deleted${NC}"
        echo
    fi
    
    show_system_info
    
    # Confirmation
    if [[ "$DRY_RUN" != true ]]; then
        echo -e "${YELLOW}⚠️  This will delete files permanently. Make sure you have backups!${NC}"
        read -p "Continue? (y/N): " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            echo "Cleanup cancelled."
            exit 0
        fi
        echo
    fi
    
    # Run cleanup categories
    cleanup_system_caches
    cleanup_development_tools
    cleanup_user_data
    cleanup_logs_and_temp
    
    # Final summary
    show_summary
    
    log "INFO" "Cleanup session completed successfully"
}

# Trap for cleanup on exit
trap 'log "INFO" "Script interrupted by user"' INT TERM

# Run main function
main "$@"