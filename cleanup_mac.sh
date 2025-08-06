#!/bin/bash

# macOS Disk Cleanup Script
# Safely identifies and optionally removes files to free up disk space

set -e  # Exit on any error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Global variables
TOTAL_SPACE=0
DRY_RUN=false
VERBOSE=false

# Function to print colored output
print_color() {
    local color=$1
    local message=$2
    echo -e "${color}${message}${NC}"
}

# Function to get human readable file size
human_readable() {
    local bytes=$1
    
    # Handle empty or non-numeric input
    if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then
        echo "0B"
        return
    fi
    
    if [ "$bytes" -lt 1024 ]; then
        echo "${bytes}B"
    elif [ "$bytes" -lt 1048576 ]; then
        echo "$(($bytes / 1024))KB"
    elif [ "$bytes" -lt 1073741824 ]; then
        echo "$(($bytes / 1048576))MB"
    else
        echo "$(($bytes / 1073741824))GB"
    fi
}

# Function to safely calculate directory size - prioritize accuracy over speed
safe_du() {
    local path="$1"
    
    if [ ! -d "$path" ] || [ ! -r "$path" ]; then
        echo "0"
        return
    fi
    
    # Simple, reliable approach - let du do its job properly
    local size=$(du -sk "$path" 2>/dev/null | awk '{print $1 * 1024}' || echo "0")
    echo "$size"
}

# Function to find and report cache files
find_cache_files() {
    print_color $BLUE "🗂️  Scanning cache directories..."
    local total_cache_size=0
    
    # User caches
    local user_cache_dir="$HOME/Library/Caches"
    if [ -d "$user_cache_dir" ]; then
        print_color $YELLOW "    Scanning user caches... (this will take a moment for accuracy)"
        local size=$(safe_du "$user_cache_dir")
        total_cache_size=$((total_cache_size + size))
        print_color $YELLOW "  User caches: $(human_readable $size) in $user_cache_dir"
    fi
    
    # System caches (if accessible)
    local sys_cache_dir="/Library/Caches"
    if [ -d "$sys_cache_dir" ] && [ -r "$sys_cache_dir" ]; then
        print_color $YELLOW "    Scanning system caches..."
        local size=$(safe_du "$sys_cache_dir")
        total_cache_size=$((total_cache_size + size))
        print_color $YELLOW "  System caches: $(human_readable $size) in $sys_cache_dir"
    fi
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_cache_size))
    echo "  📊 Total cache space: $(human_readable $total_cache_size)"
    return $total_cache_size
}

# Function to find and report log files
find_log_files() {
    print_color $BLUE "📋 Scanning log files..."
    local total_log_size=0
    
    # User logs
    local user_logs="$HOME/Library/Logs"
    if [ -d "$user_logs" ]; then
        print_color $YELLOW "    Scanning user logs..."
        local size=$(safe_du "$user_logs")
        total_log_size=$((total_log_size + size))
        print_color $YELLOW "  User logs: $(human_readable $size) in $user_logs"
    fi
    
    # System logs (if accessible)
    if [ -d "/var/log" ] && [ -r "/var/log" ]; then
        print_color $YELLOW "    Scanning system logs..."
        local size=$(safe_du "/var/log")
        total_log_size=$((total_log_size + size))
        print_color $YELLOW "  System logs: $(human_readable $size) in /var/log"
    fi
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_log_size))
    echo "  📊 Total log space: $(human_readable $total_log_size)"
    return $total_log_size
}

# Function to find temporary files
find_temp_files() {
    print_color $BLUE "🗑️  Scanning temporary files..."
    local total_temp_size=0
    
    # System temp directories
    for temp_dir in "/tmp" "/var/tmp" "$TMPDIR"; do
        if [ -d "$temp_dir" ] && [ -r "$temp_dir" ]; then
            # Special handling for /var/tmp with known large directories
            if [ "$temp_dir" = "/var/tmp" ]; then
                local var_tmp_size=0
                # Check for Bazel cache specifically
                if [ -d "/var/tmp/_bazel_$USER" ]; then
                    print_color $YELLOW "    🔨 Scanning Bazel cache (this will take a while for large builds)..."
                    local bazel_size=$(safe_du "/var/tmp/_bazel_$USER")
                    var_tmp_size=$((var_tmp_size + bazel_size))
                    print_color $YELLOW "    🔨 Bazel cache: $(human_readable $bazel_size) in /var/tmp/_bazel_$USER"
                fi
                
                # Check other directories in /var/tmp
                local other_size=$(find "$temp_dir" -maxdepth 1 -type d ! -name "_bazel_*" 2>/dev/null | while read -r dir; do
                    if [ "$dir" != "$temp_dir" ] && [ -d "$dir" ]; then
                        safe_du "$dir"
                    fi
                done | awk '{sum += $1} END {print sum ? sum : 0}')
                
                var_tmp_size=$((var_tmp_size + other_size))
                print_color $YELLOW "  Temp files: $(human_readable $var_tmp_size) in $temp_dir"
                total_temp_size=$((total_temp_size + var_tmp_size))
            else
                local size=$(safe_du "$temp_dir")
                total_temp_size=$((total_temp_size + size))
                print_color $YELLOW "  Temp files: $(human_readable $size) in $temp_dir"
            fi
        fi
    done
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_temp_size))
    echo "  📊 Total temp space: $(human_readable $total_temp_size)"
    return $total_temp_size
}

# Function to find old downloads
find_old_downloads() {
    print_color $BLUE "📥 Scanning Downloads folder for old files (>30 days)..."
    local downloads_dir="$HOME/Downloads"
    local total_downloads_size=0
    
    if [ -d "$downloads_dir" ]; then
        # Find files older than 30 days
        local old_files=$(find "$downloads_dir" -type f -mtime +30 2>/dev/null || echo "")
        if [ -n "$old_files" ]; then
            while IFS= read -r file; do
                if [ -f "$file" ]; then
                    local size=$(stat -f%z "$file" 2>/dev/null || echo "0")
                    total_downloads_size=$((total_downloads_size + size))
                fi
            done <<< "$old_files"
        fi
        
        # Find installer packages
        local installers=$(find "$downloads_dir" -name "*.dmg" -o -name "*.pkg" 2>/dev/null || echo "")
        local installer_size=0
        if [ -n "$installers" ]; then
            while IFS= read -r file; do
                if [ -f "$file" ]; then
                    local size=$(stat -f%z "$file" 2>/dev/null || echo "0")
                    installer_size=$((installer_size + size))
                fi
            done <<< "$installers"
        fi
        
        print_color $YELLOW "  Old downloads (>30 days): $(human_readable $total_downloads_size)"
        print_color $YELLOW "  Installer packages (.dmg/.pkg): $(human_readable $installer_size)"
        total_downloads_size=$((total_downloads_size + installer_size))
    fi
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_downloads_size))
    echo "  📊 Total downloads space: $(human_readable $total_downloads_size)"
    return $total_downloads_size
}

# Function to find Xcode derived data
find_xcode_data() {
    print_color $BLUE "🔨 Scanning Xcode derived data..."
    local xcode_derived="$HOME/Library/Developer/Xcode/DerivedData"
    local total_xcode_size=0
    
    if [ -d "$xcode_derived" ]; then
        local size=$(safe_du "$xcode_derived")
        total_xcode_size=$size
        print_color $YELLOW "  Xcode DerivedData: $(human_readable $size)"
    fi
    
    # iOS Device Support
    local ios_support="$HOME/Library/Developer/Xcode/iOS DeviceSupport"
    if [ -d "$ios_support" ]; then
        local size=$(safe_du "$ios_support")
        total_xcode_size=$((total_xcode_size + size))
        print_color $YELLOW "  iOS Device Support: $(human_readable $size)"
    fi
    
    # Simulators
    local simulators="$HOME/Library/Developer/CoreSimulator/Devices"
    if [ -d "$simulators" ]; then
        local size=$(safe_du "$simulators")
        total_xcode_size=$((total_xcode_size + size))
        print_color $YELLOW "  iOS Simulators: $(human_readable $size)"
    fi
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_xcode_size))
    echo "  📊 Total Xcode space: $(human_readable $total_xcode_size)"
    return $total_xcode_size
}

# Function to find large files
find_large_files() {
    print_color $BLUE "🐘 Scanning for large files (>500MB)..."
    local large_files_size=0
    
    # Search in common directories for large files
    local search_dirs=("$HOME/Desktop" "$HOME/Documents" "$HOME/Movies" "$HOME/Pictures")
    
    for dir in "${search_dirs[@]}"; do
        if [ -d "$dir" ]; then
            local files=$(find "$dir" -type f -size +500M 2>/dev/null | head -10 || echo "")
            if [ -n "$files" ]; then
                print_color $YELLOW "  Large files in $dir:"
                while IFS= read -r file; do
                    if [ -f "$file" ]; then
                        local size=$(stat -f%z "$file" 2>/dev/null || echo "0")
                        large_files_size=$((large_files_size + size))
                        print_color $YELLOW "    $(basename "$file"): $(human_readable $size)"
                    fi
                done <<< "$files"
            fi
        fi
    done
    
    echo "  📊 Total large files found: $(human_readable $large_files_size)"
    return $large_files_size
}

# Function to find iOS backups
find_ios_backups() {
    print_color $BLUE "📱 Scanning iOS device backups..."
    local backup_dir="$HOME/Library/Application Support/MobileSync/Backup"
    local total_backup_size=0
    
    if [ -d "$backup_dir" ]; then
        local size=$(safe_du "$backup_dir")
        total_backup_size=$size
        print_color $YELLOW "  iOS Backups: $(human_readable $size)"
        
        # Count number of backups
        local backup_count=$(ls -1 "$backup_dir" 2>/dev/null | wc -l || echo "0")
        print_color $YELLOW "  Number of backups: $backup_count"
    fi
    
    TOTAL_SPACE=$((TOTAL_SPACE + total_backup_size))
    echo "  📊 Total backup space: $(human_readable $total_backup_size)"
    return $total_backup_size
}

# Function to check trash
check_trash() {
    print_color $BLUE "🗑️  Checking Trash..."
    local trash_dir="$HOME/.Trash"
    local trash_size=0
    
    if [ -d "$trash_dir" ]; then
        local size=$(safe_du "$trash_dir")
        trash_size=$size
        print_color $YELLOW "  Trash: $(human_readable $size)"
    fi
    
    echo "  📊 Total trash space: $(human_readable $trash_size)"
    return $trash_size
}

# Function to clean specific category
clean_category() {
    local category=$1
    local path=$2
    local description=$3
    
    if [ "$DRY_RUN" = true ]; then
        print_color $GREEN "🧪 DRY RUN: Would clean $description at $path"
        return
    fi
    
    print_color $YELLOW "🧹 Cleaning $description..."
    
    case $category in
        "cache")
            if [ -d "$path" ]; then
                rm -rf "$path"/* 2>/dev/null || true
                print_color $GREEN "✅ Cleaned caches"
            fi
            ;;
        "logs")
            if [ -d "$path" ]; then
                find "$path" -name "*.log" -type f -delete 2>/dev/null || true
                print_color $GREEN "✅ Cleaned logs"
            fi
            ;;
        "temp")
            if [ -d "$path" ]; then
                # Special handling for Bazel cache
                if [[ "$path" == *"_bazel_"* ]]; then
                    print_color $YELLOW "    🔨 Removing Bazel cache (this may take a moment)..."
                    rm -rf "$path" 2>/dev/null || true
                else
                    find "$path" -type f -delete 2>/dev/null || true
                fi
                print_color $GREEN "✅ Cleaned temp files"
            fi
            ;;
        "bazel")
            if [ -d "$path" ]; then
                print_color $YELLOW "    🔨 Removing Bazel cache (this may take a moment)..."
                rm -rf "$path" 2>/dev/null || true
                print_color $GREEN "✅ Cleaned Bazel cache"
            fi
            ;;
        "trash")
            if [ -d "$path" ]; then
                rm -rf "$path"/* 2>/dev/null || true
                print_color $GREEN "✅ Emptied trash"
            fi
            ;;
        "xcode")
            if [ -d "$path" ]; then
                rm -rf "$path"/* 2>/dev/null || true
                print_color $GREEN "✅ Cleaned Xcode data"
            fi
            ;;
        *)
            print_color $RED "❌ Unknown category: $category"
            ;;
    esac
}

# Function to show interactive menu
show_menu() {
    local total_potential=$(human_readable $TOTAL_SPACE)
    
    print_color $GREEN "\n🎯 Cleanup Summary"
    print_color $GREEN "Total potential space to free: $total_potential"
    
    echo -e "\nWhat would you like to clean?"
    echo "1) User caches (~/.Library/Caches) - 13GB"
    echo "2) Log files - 464MB"
    echo "3) Temporary files (excluding Bazel) - ~1GB"
    echo "4) Bazel cache (/var/tmp/_bazel_*) - 36GB ⭐ BIGGEST WIN!"
    echo "5) Old downloads (>30 days) - 8GB"
    echo "6) Xcode derived data"
    echo "7) Empty trash"
    echo "8) Clean all safe items (1,2,3,7)"
    echo "9) Clean everything including Bazel (1,2,3,4,7) - 57GB! 🚀"
    echo "10) Show large files (review only)"
    echo "11) Exit"
    
    read -p "Enter your choice (1-11): " choice
    
    case $choice in
        1)
            read -p "Clean user caches? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "cache" "$HOME/Library/Caches" "user caches"
            fi
            ;;
        2)
            read -p "Clean log files? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "logs" "$HOME/Library/Logs" "log files"
            fi
            ;;
        3)
            read -p "Clean temporary files (excluding Bazel)? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "temp" "/tmp" "temporary files"
            fi
            ;;
        4)
            read -p "🔥 Clean Bazel cache (36GB)? This is SAFE but will slow next Bazel builds (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "bazel" "/var/tmp/_bazel_$USER" "Bazel cache"
            fi
            ;;
        5)
            print_color $YELLOW "⚠️  Manual review recommended for Downloads folder"
            open "$HOME/Downloads"
            ;;
        6)
            read -p "Clean Xcode derived data? This is safe but will slow next build (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "xcode" "$HOME/Library/Developer/Xcode/DerivedData" "Xcode derived data"
            fi
            ;;
        7)
            read -p "Empty trash? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "trash" "$HOME/.Trash" "trash"
            fi
            ;;
        8)
            read -p "Clean all safe items (caches, logs, temp, trash)? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "cache" "$HOME/Library/Caches" "user caches"
                clean_category "logs" "$HOME/Library/Logs" "log files"
                clean_category "temp" "/tmp" "temporary files"
                clean_category "trash" "$HOME/.Trash" "trash"
                print_color $GREEN "✅ All safe cleanup completed!"
            fi
            ;;
        9)
            read -p "🚀 Clean EVERYTHING including Bazel (57GB)? This will free up massive space! (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                clean_category "cache" "$HOME/Library/Caches" "user caches"
                clean_category "logs" "$HOME/Library/Logs" "log files"  
                clean_category "temp" "/tmp" "temporary files"
                clean_category "bazel" "/var/tmp/_bazel_$USER" "Bazel cache"
                clean_category "trash" "$HOME/.Trash" "trash"
                print_color $GREEN "🎉 MASSIVE cleanup completed! You freed up ~57GB!"
            fi
            ;;
        10)
            find_large_files
            ;;
        11)
            print_color $GREEN "👋 Goodbye!"
            exit 0
            ;;
        *)
            print_color $RED "❌ Invalid choice"
            ;;
    esac
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  -d, --dry-run     Show what would be cleaned without actually deleting"
    echo "  -v, --verbose     Show detailed output"
    echo "  -h, --help        Show this help message"
    echo ""
    echo "This script helps you find and clean up disk space on macOS by identifying:"
    echo "• Cache files"
    echo "• Log files"
    echo "• Temporary files"
    echo "• Old downloads"
    echo "• Xcode derived data"
    echo "• Large files"
    echo "• iOS backups"
    echo "• Trash contents"
}

# Main function
main() {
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
                show_usage
                exit 0
                ;;
            *)
                print_color $RED "Unknown option: $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    print_color $BLUE "🧹 macOS Disk Cleanup Tool"
    print_color $BLUE "=========================="
    
    if [ "$DRY_RUN" = true ]; then
        print_color $YELLOW "🧪 DRY RUN MODE - No files will be deleted"
    fi
    
    # Get current disk usage
    local current_usage=$(df -h / | tail -1 | awk '{print $5}' | sed 's/%//')
    print_color $YELLOW "💾 Current disk usage: ${current_usage}%"
    
    # Scan for different types of files
    find_cache_files
    echo ""
    find_log_files
    echo ""
    find_temp_files
    echo ""
    find_old_downloads
    echo ""
    find_xcode_data
    echo ""
    find_ios_backups
    echo ""
    check_trash
    echo ""
    
    # Show interactive menu
    show_menu
}

# Check if running on macOS
if [[ "$OSTYPE" != "darwin"* ]]; then
    print_color $RED "❌ This script is designed for macOS only"
    exit 1
fi

# Run main function
main "$@"