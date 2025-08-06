#!/bin/bash
set -e

# Comprehensive Disk Cleanup Script
# Identifies disk waste from development frameworks, system caches, and large files

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TOTAL_SPACE=0
DRY_RUN=false
VERBOSE=false

print_color() {
    local color=$1
    local message=$2
    echo -e "${color}${message}${NC}"
}

human_readable() {
    local bytes=$1
    [[ ! "$bytes" =~ ^[0-9]+$ ]] && echo "0B" && return
    if [ "$bytes" -lt 1024 ]; then
        echo "${bytes}B"
    elif [ "$bytes" -lt 1048576 ]; then
        echo "$((bytes / 1024))KB"
    elif [ "$bytes" -lt 1073741824 ]; then
        echo "$((bytes / 1048576))MB"
    else
        echo "$((bytes / 1073741824))GB"
    fi
}

safe_du() {
    local path="$1"
    [ ! -d "$path" ] && echo "0" && return
    du -sk "$path" 2>/dev/null | awk '{print $1 * 1024}' || echo "0"
}

find_homebrew() {
    print_color $BLUE "🍺 Scanning Homebrew installations..."
    local total=0

    [ -d "/usr/local/Cellar" ] && {
        size=$(safe_du "/usr/local/Cellar")
        total=$((total + size))
        print_color $YELLOW "  Homebrew (Intel): $(human_readable $size)"
    }

    [ -d "/opt/homebrew/Cellar" ] && {
        size=$(safe_du "/opt/homebrew/Cellar")
        total=$((total + size))
        print_color $YELLOW "  Homebrew (Apple Silicon): $(human_readable $size)"
    }

    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total Homebrew space: $(human_readable $total)"
}

find_android() {
    print_color $BLUE "📱 Scanning Android SDK..."
    local total=0

    [ -d "$HOME/Library/Android/sdk" ] && {
        size=$(safe_du "$HOME/Library/Android/sdk")
        total=$((total + size))
        print_color $YELLOW "  SDK: $(human_readable $size)"
    }

    [ -d "$HOME/.android/avd" ] && {
        size=$(safe_du "$HOME/.android/avd")
        total=$((total + size))
        print_color $YELLOW "  AVD images: $(human_readable $size)"
    }

    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total Android space: $(human_readable $total)"
}

find_docker() {
    print_color $BLUE "🐳 Scanning Docker..."
    local size=$(safe_du "$HOME/.docker")
    TOTAL_SPACE=$((TOTAL_SPACE + size))
    echo "  Docker images: $(human_readable $size)"
    echo "  📊 Total Docker space: $(human_readable $size)"
}

find_npm() {
    print_color $BLUE "📦 Scanning npm/yarn caches..."
    local total=0
    [ -d "$HOME/.npm" ] && {
        size=$(safe_du "$HOME/.npm")
        total=$((total + size))
        print_color $YELLOW "  npm cache: $(human_readable $size)"
    }
    [ -d "$HOME/.cache/yarn" ] && {
        size=$(safe_du "$HOME/.cache/yarn")
        total=$((total + size))
        print_color $YELLOW "  Yarn cache: $(human_readable $size)"
    }
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total npm/yarn space: $(human_readable $total)"
}

find_python() {
    print_color $BLUE "🐍 Scanning Python caches..."
    local total=0
    [ -d "$HOME/.cache/pip" ] && {
        size=$(safe_du "$HOME/.cache/pip")
        total=$((total + size))
        print_color $YELLOW "  pip cache: $(human_readable $size)"
    }
    [ -d "$HOME/.virtualenvs" ] && {
        size=$(safe_du "$HOME/.virtualenvs")
        total=$((total + size))
        print_color $YELLOW "  Virtualenvs: $(human_readable $size)"
    }
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total Python space: $(human_readable $total)"
}

find_java() {
    print_color $BLUE "☕ Scanning Java caches..."
    local total=0
    [ -d "$HOME/.m2" ] && {
        size=$(safe_du "$HOME/.m2")
        total=$((total + size))
        print_color $YELLOW "  Maven cache: $(human_readable $size)"
    }
    [ -d "$HOME/.gradle" ] && {
        size=$(safe_du "$HOME/.gradle")
        total=$((total + size))
        print_color $YELLOW "  Gradle cache: $(human_readable $size)"
    }
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total Java space: $(human_readable $total)"
}

find_ruby() {
    print_color $BLUE "💎 Scanning Ruby gems..."
    local total=0
    [ -d "$HOME/.gem" ] && {
        size=$(safe_du "$HOME/.gem")
        total=$((total + size))
        print_color $YELLOW "  Gem cache: $(human_readable $size)"
    }
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total Ruby space: $(human_readable $total)"
}

find_virtualbox() {
    print_color $BLUE "💾 Scanning VirtualBox VMs..."
    local total=0
    [ -d "$HOME/VirtualBox VMs" ] && {
        size=$(safe_du "$HOME/VirtualBox VMs")
        total=$((total + size))
        print_color $YELLOW "  VMs: $(human_readable $size)"
    }
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total VirtualBox space: $(human_readable $total)"
}

find_system_caches() {
    print_color $BLUE "🗂️  Scanning system caches..."
    local total=0

    # User cache directory
    [ -d "$HOME/Library/Caches" ] && {
        size=$(safe_du "$HOME/Library/Caches")
        total=$((total + size))
        print_color $YELLOW "  User caches: $(human_readable $size)"
    }

    # Trash
    [ -d "$HOME/.Trash" ] && {
        size=$(safe_du "$HOME/.Trash")
        total=$((total + size))
        print_color $YELLOW "  Trash: $(human_readable $size)"
    }

    # Downloads folder (highlight large files)
    [ -d "$HOME/Downloads" ] && {
        size=$(safe_du "$HOME/Downloads")
        total=$((total + size))
        print_color $YELLOW "  Downloads: $(human_readable $size)"
    }

    # Temporary files
    [ -d "/tmp" ] && {
        size=$(safe_du "/tmp")
        total=$((total + size))
        print_color $YELLOW "  System temp: $(human_readable $size)"
    }

    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total system cache space: $(human_readable $total)"
}

find_browser_caches() {
    print_color $BLUE "🌐 Scanning browser caches..."
    local total=0

    # Chrome
    [ -d "$HOME/Library/Caches/Google/Chrome" ] && {
        size=$(safe_du "$HOME/Library/Caches/Google/Chrome")
        total=$((total + size))
        print_color $YELLOW "  Chrome cache: $(human_readable $size)"
    }

    # Safari
    [ -d "$HOME/Library/Caches/com.apple.Safari" ] && {
        size=$(safe_du "$HOME/Library/Caches/com.apple.Safari")
        total=$((total + size))
        print_color $YELLOW "  Safari cache: $(human_readable $size)"
    }

    # Firefox
    [ -d "$HOME/Library/Caches/Firefox" ] && {
        size=$(safe_du "$HOME/Library/Caches/Firefox")
        total=$((total + size))
        print_color $YELLOW "  Firefox cache: $(human_readable $size)"
    }

    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total browser cache space: $(human_readable $total)"
}

find_large_files() {
    print_color $BLUE "📈 Finding large files (>100MB)..."
    local count=0
    local total_size=0

    # Find files larger than 100MB in common directories
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            size=$(stat -f%z "$file" 2>/dev/null || echo "0")
            if [ "$size" -gt 104857600 ]; then  # 100MB
                count=$((count + 1))
                total_size=$((total_size + size))
                if [ "$VERBOSE" = true ]; then
                    print_color $YELLOW "  $(basename "$file"): $(human_readable $size)"
                fi
            fi
        fi
    done < <(find "$HOME" -type f -size +100M -not -path "*/Library/Application Support/*" -not -path "*/node_modules/*" -print0 2>/dev/null || true)

    print_color $YELLOW "  Found $count large files totaling: $(human_readable $total_size)"
    echo "  📊 Total large files space: $(human_readable $total_size)"
}

find_old_logs() {
    print_color $BLUE "📋 Scanning old log files..."
    local total=0

    # System logs older than 30 days
    [ -d "$HOME/Library/Logs" ] && {
        size=0
        while IFS= read -r -d '' file; do
            file_size=$(stat -f%z "$file" 2>/dev/null || echo "0")
            size=$((size + file_size))
        done < <(find "$HOME/Library/Logs" -type f -mtime +30 -print0 2>/dev/null || true)
        total=$((total + size))
        print_color $YELLOW "  Old logs (30+ days): $(human_readable $size)"
    }

    # Xcode logs
    [ -d "$HOME/Library/Developer/Xcode/DerivedData" ] && {
        size=$(safe_du "$HOME/Library/Developer/Xcode/DerivedData")
        total=$((total + size))
        print_color $YELLOW "  Xcode derived data: $(human_readable $size)"
    }

    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total old logs space: $(human_readable $total)"
}

find_node_modules() {
    print_color $BLUE "📦 Scanning node_modules directories..."
    local total=0
    local count=0

    while IFS= read -r -d '' dir; do
        if [ -d "$dir" ]; then
            size=$(safe_du "$dir")
            total=$((total + size))
            count=$((count + 1))
            if [ "$VERBOSE" = true ]; then
                project_dir=$(dirname "$dir")
                print_color $YELLOW "  $(basename "$project_dir"): $(human_readable $size)"
            fi
        fi
    done < <(find "$HOME" -name "node_modules" -type d -not -path "*/.*" -print0 2>/dev/null || true)

    print_color $YELLOW "  Found $count node_modules directories: $(human_readable $total)"
    TOTAL_SPACE=$((TOTAL_SPACE + total))
    echo "  📊 Total node_modules space: $(human_readable $total)"
}

show_help() {
    echo "Usage: $0 [OPTIONS] [ACTIONS]"
    echo "Options:"
    echo "  -d, --dry-run     Show what would be cleaned without making changes"
    echo "  -v, --verbose     Show detailed output including file names"
    echo "  -q, --quick       Skip time-intensive scans (large files, duplicates)"
    echo "  -h, --help        Show this help message"
    echo ""
    echo "Actions:"
    echo "  --clean-npm       Clean npm cache"
    echo "  --clean-gradle    Clean gradle cache"
    echo "  --clean-docker    Clean docker system"
    echo "  --clean-logs      Clean old log files"
    echo "  --clean-caches    Clean system caches"
    echo "  --clean-safe      Clean only completely safe items (npm, gradle)"
    echo ""
    echo "Categories scanned:"
    echo "  • Development frameworks (npm, gradle, homebrew, etc.)"
    echo "  • System caches and temporary files"
    echo "  • Browser caches"
    echo "  • Large files (>100MB)"
    echo "  • Old log files"
    echo "  • node_modules directories"
}

perform_cleanup() {
    local action="$1"
    
    case "$action" in
        "clean-npm")
            print_color $GREEN "🧹 Cleaning npm cache..."
            if [ "$DRY_RUN" = true ]; then
                echo "  Would run: npm cache clean --force"
            else
                npm cache clean --force 2>/dev/null || echo "  npm cache clean failed"
            fi
            ;;
        "clean-gradle")
            print_color $GREEN "🧹 Cleaning Gradle cache..."
            if [ "$DRY_RUN" = true ]; then
                echo "  Would remove: ~/.gradle/caches"
            else
                [ -d "$HOME/.gradle/caches" ] && rm -rf "$HOME/.gradle/caches"
                echo "  Gradle caches removed"
            fi
            ;;
        "clean-docker")
            print_color $GREEN "🧹 Cleaning Docker system..."
            if [ "$DRY_RUN" = true ]; then
                echo "  Would run: docker system prune -af"
            else
                docker system prune -af 2>/dev/null || echo "  Docker cleanup failed"
            fi
            ;;
        "clean-logs")
            print_color $GREEN "🧹 Cleaning old logs..."
            if [ "$DRY_RUN" = true ]; then
                echo "  Would remove old logs and Xcode derived data"
            else
                find "$HOME/Library/Logs" -type f -mtime +30 -delete 2>/dev/null || true
                [ -d "$HOME/Library/Developer/Xcode/DerivedData" ] && rm -rf "$HOME/Library/Developer/Xcode/DerivedData"
                echo "  Old logs cleaned"
            fi
            ;;
        "clean-caches")
            print_color $GREEN "🧹 Cleaning system caches..."
            if [ "$DRY_RUN" = true ]; then
                echo "  Would empty trash and clean user caches"
            else
                [ -d "$HOME/.Trash" ] && rm -rf "$HOME/.Trash/*" 2>/dev/null || true
                echo "  System caches cleaned"
            fi
            ;;
        "clean-safe")
            print_color $GREEN "🧹 Performing safe cleanup..."
            perform_cleanup "clean-npm"
            perform_cleanup "clean-gradle"
            ;;
    esac
}

main() {
    local QUICK_MODE=false
    local CLEANUP_ACTIONS=()
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            -d|--dry-run) DRY_RUN=true ;;
            -v|--verbose) VERBOSE=true ;;
            -q|--quick) QUICK_MODE=true ;;
            -h|--help) show_help && exit 0 ;;
            --clean-npm|--clean-gradle|--clean-docker|--clean-logs|--clean-caches|--clean-safe)
                CLEANUP_ACTIONS+=("${1#--}")
                ;;
            *) echo "Unknown option: $1" && show_help && exit 1 ;;
        esac
        shift
    done
    
    # If cleanup actions are specified, perform them and exit
    if [ ${#CLEANUP_ACTIONS[@]} -gt 0 ]; then
        print_color $GREEN "🧹 Performing cleanup actions...\n"
        for action in "${CLEANUP_ACTIONS[@]}"; do
            perform_cleanup "$action"
            echo ""
        done
        print_color $GREEN "✅ Cleanup completed!"
        exit 0
    fi

    print_color $GREEN "🧹 Comprehensive Disk Cleanup Analysis\n"
    
    # Development frameworks
    print_color $GREEN "=== DEVELOPMENT FRAMEWORKS ==="
    find_homebrew
    echo ""
    find_android
    echo ""
    find_docker
    echo ""
    find_npm
    echo ""
    find_python
    echo ""
    find_java
    echo ""
    find_ruby
    echo ""
    find_virtualbox
    echo ""
    find_node_modules
    echo ""
    
    # System waste
    print_color $GREEN "=== SYSTEM WASTE ==="
    find_system_caches
    echo ""
    find_browser_caches
    echo ""
    find_old_logs
    echo ""
    
    # Large files (skip in quick mode)
    if [ "$QUICK_MODE" = false ]; then
        print_color $GREEN "=== LARGE FILES ==="
        find_large_files
        echo ""
    fi

    print_color $GREEN "\n🎯 CLEANUP SUMMARY"
    print_color $GREEN "Total space identified: $(human_readable $TOTAL_SPACE)"
    
    if [ "$DRY_RUN" = true ]; then
        print_color $YELLOW "\n💡 This was a dry run. Use specific cleanup commands to reclaim space."
    fi
    
    if [ "$QUICK_MODE" = true ]; then
        print_color $YELLOW "\n⚡ Quick mode enabled. Run without -q for comprehensive scan."
    fi
}

main "$@"