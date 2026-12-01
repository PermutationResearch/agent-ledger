# agl Troubleshooting

## The Doctor Command

```bash
agl doctor                            # Run full diagnostics
```

Checks:
- Database integrity
- Schema version
- JSONL sync status
- Configuration validity
- Path permissions

---

## Common Errors and Fixes

### "Database locked"

```bash
# Check for other agl processes
pgrep -f "agl "

# Force close and retry
agl sync --status  # Safe read-only check
```

### "Issue not found"

```bash
# Check if issue exists
agl list --json | jq '.issues[] | select(.id == "<id>")'

# Check for similar IDs
agl search "keyword" --json
```

### "Prefix mismatch"

```bash
# Check your prefix
br config get id.prefix

# Import with validation skip (careful!)
agl sync --import-only --skip-prefix-validation
```

### Worktree Error

If you get `failed to create worktree: 'main' is already checked out`:

```bash
git branch beads-sync main
git push -u origin beads-sync
agl config set sync.branch beads-sync
```

Always use a dedicated sync branch that you never check out directly.

### Sync Issues After Git Merge

```bash
# 1. Check for JSONL merge conflicts
git status .beads/

# 2. If conflicts, resolve manually then:
agl sync --import-only

# 3. If database seems stale:
agl doctor
```

---

## Debugging

```bash
# Verbose output
agl -v list

# Debug output
agl -vv list

# Full trace logs
RUST_LOG=debug agl list
```

---

## Quick Health Check

```bash
agl doctor                    # Full diagnostics
agl dep cycles                # Must be empty
agl config list               # Check settings
which agl                     # Verify agl is installed
agl version                   # Check version
```
