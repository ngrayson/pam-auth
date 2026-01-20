# How to Apply Faillock Configuration

## Problem

By default, `pam_faillock` may lock accounts after just 1 failed password attempt, making the system unusable. We want it to:
- Lock after **10 failed attempts** (not 1)
- Unlock after **60 seconds** automatically
- Use a **15-minute window** for counting failures

## Solution: Global Configuration File

Use `/etc/security/faillock.conf` (global config file) instead of inline parameters. This is more reliable.

## Quick Apply

**Run the script:**
```bash
sudo /home/wiz/Agent/apply-faillock-config.sh
```

That's it! The script will:
1. Configure `/etc/security/faillock.conf` with correct settings
2. Update `/etc/pam.d/system-auth` to use the global config
3. Verify the configuration is correct

## Manual Process (if you prefer)

### Step 1: Configure Global File

Edit `/etc/security/faillock.conf`:

```bash
sudo nano /etc/security/faillock.conf
```

Set these values:
```
deny = 10
fail_interval = 900
unlock_time = 60
silent
```

### Step 2: Update PAM Config

Edit `/etc/pam.d/system-auth`:

```bash
sudo nano /etc/pam.d/system-auth
```

Find these two lines:
```
auth       required                    pam_faillock.so preauth ...
auth       [default=die]               pam_faillock.so authfail ...
```

Change them to (remove all inline parameters):
```
auth       required                    pam_faillock.so preauth silent
auth       [default=die]               pam_faillock.so authfail
```

### Step 3: Verify

Check the configuration:
```bash
# Check global config
grep -E "^(deny|fail_interval|unlock_time)" /etc/security/faillock.conf

# Check PAM config (should NOT have inline parameters)
grep "pam_faillock.so" /etc/pam.d/system-auth | grep -E "(preauth|authfail)"
```

## Configuration Values Explained

- **deny = 10**: Lock account after 10 consecutive failed attempts
- **fail_interval = 900**: Count failures within a 15-minute (900 second) window
- **unlock_time = 60**: Automatically unlock account after 60 seconds
- **silent**: Don't show lockout messages to users

## Expected Behavior

- **Attempts 1-9**: Account does NOT lock, authentication fails but account remains usable
- **Attempt 10**: Account locks (if within 15-minute window)
- **After 60 seconds**: Account automatically unlocks
- **Successful auth**: Counter resets to 0

## Testing

After applying, test it works:

```bash
# Reset faillock
sudo faillock --user $(whoami) --reset

# Make 1 failed attempt (enter wrong password)
sudo -v

# Check status - should show 1 failure but NOT locked
sudo faillock --user $(whoami)

# Try correct password - should work
sudo -v
```

## If Configuration Gets Reverted

If the configuration gets wiped (by snapshot rollback, package update, etc.):

**Just re-run the script:**
```bash
sudo /home/wiz/Agent/apply-faillock-config.sh
```

## Troubleshooting

### Account is locked

**Unlock immediately:**
```bash
sudo faillock --user $(whoami) --reset
```

**Or wait 60 seconds** for automatic unlock.

### Check current status

```bash
# Check faillock status
sudo faillock --user $(whoami)

# Verify configuration
sudo /home/wiz/Agent/apply-faillock-config.sh verify
```

### Configuration not working

1. Verify global config file exists and has correct values
2. Verify PAM config doesn't have inline parameters
3. Reset faillock database: `sudo rm -rf /var/run/faillock/*`
4. Test again

## Files Modified

- `/etc/security/faillock.conf` - Global configuration (primary)
- `/etc/pam.d/system-auth` - PAM configuration (references global config)

## Why This Approach?

- **Global config file** is more reliable than inline parameters
- **Single source of truth** - easier to maintain
- **Less likely to be overwritten** by package updates
- **Simple to reapply** if needed
