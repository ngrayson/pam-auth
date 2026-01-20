#!/bin/bash
# Apply Faillock Configuration
# Simple script to configure faillock with correct settings

set -euo pipefail

PAM_AUTH_FILE="/etc/pam.d/system-auth"
FAILLOCK_CONF="/etc/security/faillock.conf"

DENY_COUNT=10
FAIL_INTERVAL=900
UNLOCK_TIME=60

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

check_root() {
    if [ "$EUID" -ne 0 ]; then 
        log_error "This script must be run as root (use sudo)"
        exit 1
    fi
}

configure_global_file() {
    log_info "Configuring /etc/security/faillock.conf"
    
    cat > "$FAILLOCK_CONF" << EOF
# Configuration for locking the user after multiple failed
# authentication attempts.

# The directory where the user files with the failure records are kept.
dir = /var/run/faillock

# Deny access if the number of consecutive authentication failures
# for this user during the recent interval exceeds n tries.
deny = ${DENY_COUNT}

# The length of the interval during which the consecutive
# authentication failures must happen for the user account
# lock out is n seconds.
fail_interval = ${FAIL_INTERVAL}

# The access will be re-enabled after n seconds after the lock out.
unlock_time = ${UNLOCK_TIME}

# Don't print informative messages (silent mode)
silent
EOF
    
    log_info "✓ Global configuration file updated"
}

update_pam_config() {
    log_info "Updating /etc/pam.d/system-auth"
    
    # Backup original
    if [ ! -f "${PAM_AUTH_FILE}.backup" ]; then
        cp "$PAM_AUTH_FILE" "${PAM_AUTH_FILE}.backup"
        log_info "✓ Backup created: ${PAM_AUTH_FILE}.backup"
    fi
    
    # Update preauth line - remove inline parameters, use global config
    sed -i "s|auth[[:space:]]*required[[:space:]]*pam_faillock.so preauth[^[:space:]]*|auth       required                    pam_faillock.so preauth silent|" "$PAM_AUTH_FILE"
    
    # Update authfail line - remove inline parameters
    sed -i "s|auth[[:space:]]*\[default=die\][[:space:]]*pam_faillock.so authfail[^[:space:]]*|auth       [default=die]               pam_faillock.so authfail|" "$PAM_AUTH_FILE"
    
    log_info "✓ PAM configuration updated"
}

verify_config() {
    log_info "Verifying configuration..."
    echo ""
    
    local all_ok=true
    
    # Check global config
    if [ -f "$FAILLOCK_CONF" ]; then
        if grep -q "^deny = ${DENY_COUNT}$" "$FAILLOCK_CONF"; then
            log_info "✓ Global config: deny = ${DENY_COUNT}"
        else
            log_warn "✗ Global config: deny not set correctly"
            all_ok=false
        fi
        
        if grep -q "^fail_interval = ${FAIL_INTERVAL}$" "$FAILLOCK_CONF"; then
            log_info "✓ Global config: fail_interval = ${FAIL_INTERVAL}"
        else
            log_warn "✗ Global config: fail_interval not set correctly"
            all_ok=false
        fi
        
        if grep -q "^unlock_time = ${UNLOCK_TIME}$" "$FAILLOCK_CONF"; then
            log_info "✓ Global config: unlock_time = ${UNLOCK_TIME}"
        else
            log_warn "✗ Global config: unlock_time not set correctly"
            all_ok=false
        fi
    else
        log_error "✗ Global config file not found"
        all_ok=false
    fi
    
    echo ""
    
    # Check PAM config
    local preauth=$(grep "pam_faillock.so preauth" "$PAM_AUTH_FILE" 2>/dev/null | head -1)
    local authfail=$(grep "pam_faillock.so authfail" "$PAM_AUTH_FILE" 2>/dev/null | head -1)
    
    if echo "$preauth" | grep -q "pam_faillock.so preauth" && ! echo "$preauth" | grep -q "deny="; then
        log_info "✓ PAM preauth: Using global config"
    else
        log_warn "✗ PAM preauth: Still has inline parameters or incorrect"
        echo "  $preauth"
        all_ok=false
    fi
    
    if echo "$authfail" | grep -q "pam_faillock.so authfail" && ! echo "$authfail" | grep -q "deny="; then
        log_info "✓ PAM authfail: Using global config"
    else
        log_warn "✗ PAM authfail: Still has inline parameters or incorrect"
        echo "  $authfail"
        all_ok=false
    fi
    
    echo ""
    
    if [ "$all_ok" = true ]; then
        return 0
    else
        return 1
    fi
}

show_config() {
    echo ""
    log_info "Current configuration:"
    echo ""
    echo "Global config ($FAILLOCK_CONF):"
    grep -E "^(deny|fail_interval|unlock_time|silent)" "$FAILLOCK_CONF" 2>/dev/null | sed 's/^/  /' || echo "  (not configured)"
    echo ""
    echo "PAM config ($PAM_AUTH_FILE):"
    grep "pam_faillock.so" "$PAM_AUTH_FILE" 2>/dev/null | grep -E "(preauth|authfail)" | sed 's/^/  /' || echo "  (not found)"
    echo ""
}

main() {
    check_root
    
    case "${1:-apply}" in
        apply)
            log_info "Applying faillock configuration..."
            echo ""
            
            configure_global_file
            update_pam_config
            
            echo ""
            if verify_config; then
                log_info "Configuration successfully applied and verified!"
            else
                log_warn "Configuration applied but verification found issues"
            fi
            
            show_config
            
            echo ""
            log_info "Done! Configuration is now active."
            log_info "Test with: sudo faillock --user \$(whoami) --reset && sudo -v"
            ;;
        verify)
            if verify_config; then
                log_info "Configuration validation passed!"
                show_config
                exit 0
            else
                log_warn "Configuration validation failed"
                show_config
                echo ""
                log_info "To fix, run: sudo $0 apply"
                exit 1
            fi
            ;;
        *)
            echo "Usage: $0 {apply|verify}"
            echo ""
            echo "  apply   - Apply the faillock configuration (default)"
            echo "  verify  - Verify current configuration"
            echo ""
            echo "This script configures faillock to:"
            echo "  - Lock after 10 failed attempts (not 1)"
            echo "  - Unlock after 60 seconds"
            echo "  - Use 15-minute window for counting failures"
            exit 1
            ;;
    esac
}

main "$@"
