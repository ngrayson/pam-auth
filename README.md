# PAM Authentication Configuration Tools

Tools for configuring `pam_faillock` to prevent account lockouts after single failed password attempts.

## Files

- `apply-faillock-config.sh` - Script to apply the configuration
- `APPLY-FAILLOCK-CONFIG.md` - Detailed documentation

## Quick Start

```bash
# Apply configuration
sudo ~/Stellarium/projects/cli-tools/pam-auth/apply-faillock-config.sh

# Verify configuration
sudo ~/Stellarium/projects/cli-tools/pam-auth/apply-faillock-config.sh verify
```

## What It Does

Configures `pam_faillock` to:
- Lock after **10 failed attempts** (not 1)
- Unlock after **60 seconds** automatically
- Use a **15-minute window** for counting failures

See `APPLY-FAILLOCK-CONFIG.md` for complete documentation.
