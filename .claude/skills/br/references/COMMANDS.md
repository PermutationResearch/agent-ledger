# agl Command Reference

## Global Flags

| Flag | Description |
|------|-------------|
| `--json` | JSON output (machine-readable) -- **ALWAYS use for agents** |
| `--format toon` | Token-optimized output (reduced context usage) |
| `--quiet` / `-q` | Suppress output |
| `--verbose` / `-v` | Increase verbosity (-vv for debug) |
| `--no-color` | Disable colored output |
| `--db <path>` | Override database path |
| `--actor <name>` | Set actor for audit trail |
| `--lock-timeout <ms>` | SQLite busy timeout |
| `--no-db` | JSONL-only mode (skip DB) |
| `--allow-stale` | Bypass freshness check |
| `--no-auto-flush` | Skip auto-export after mutations |
| `--no-auto-import` | Skip auto-import before reads |

## Actor Resolution

Resolve actor at runtime for all mutating commands:

```bash
ACTOR="${AGL_ACTOR:-assistant}"
```

Use `"$ACTOR"` via `--actor "$ACTOR"` in all create/update/close/reopen/comment operations.

---

## Issue Lifecycle

```bash
ACTOR="${AGL_ACTOR:-assistant}"

agl init                                              # Initialize workspace
agl create --actor "$ACTOR" "Title" -p 1 --type bug   # Create issue
agl q --actor "$ACTOR" "Quick note"                   # Quick capture (ID only)
agl show <id> --json                                  # Show issue details
agl update --actor "$ACTOR" <id> --priority 0         # Update fields
agl close --actor "$ACTOR" <id> --reason "Done"       # Close with reason
agl close --actor "$ACTOR" <id> --reason "..." --suggest-next --json  # Close and suggest next
agl close --actor "$ACTOR" <id> --reason "..." --force --json         # Force close
agl reopen --actor "$ACTOR" <id> --reason "..."       # Reopen closed issue
agl delete <id>                                       # Delete issue (tombstone)
```

### Create Options

```bash
agl create --actor "$ACTOR" "Title" \
  --priority 1 \             # 0=critical, 1=high, 2=medium, 3=low, 4=backlog
  --type task \              # task, bug, feature, epic, question, docs
  --assignee "user@..." \    # Optional assignee
  --labels backend,auth \    # Comma-separated labels
  --description "..."        # Detailed description
```

### Update Options

```bash
agl update --actor "$ACTOR" <id> \
  --title "New title" \
  --priority 0 \
  --status in_progress \     # open, in_progress, closed
  --assignee "new@..." \
  --add-label reliability \
  --parent <parent-id> \
  --claim                    # Shorthand for claim-and-start
```

### Bulk Update

```bash
agl update --actor "$ACTOR" <id1> <id2> <id3> --priority 2 --add-label triage-reviewed --json
```

---

## Querying

```bash
agl list --json                               # All issues
agl list --status open --json                 # Filter by status
agl list --status open --sort priority --json # Filter and sort
agl list --priority 0-1 --json               # Filter by priority range
agl list --assignee alice --json              # Filter by assignee

agl ready --json                              # Actionable work (not blocked)
agl blocked --json                            # Blocked issues

agl search "authentication" --json            # Full-text search
agl show <id> --json                          # Single issue detail

agl stale --days 30 --json                    # Stale issues
agl count --by status --json                  # Count with grouping
agl stats --json                              # Project statistics
agl lint --json                               # Lint issues for problems
```

---

## Dependencies

```bash
agl dep add <child> <parent>                  # child depends on parent
agl dep add <id> <depends-on> --type blocks   # Explicit block type
agl dep remove <child> <parent>               # Remove dependency
agl dep list <id> --json                      # Dependencies for issue
agl dep tree <id> --json                      # Dependency tree
agl dep cycles --json                         # Circular deps (MUST be empty!)
```

---

## Labels

```bash
agl label add <id> backend auth               # Add multiple labels
agl label remove <id> urgent                  # Remove label
agl label list <id>                           # Issue's labels
agl label list-all                            # All labels in project
```

---

## Comments

```bash
ACTOR="${AGL_ACTOR:-assistant}"
agl comments add --actor "$ACTOR" <id> --message "Triage note" --json
agl comments list <id> --json
```

---

## Sync

```bash
agl sync --flush-only                         # Export DB to JSONL
agl sync --import-only                        # Import JSONL to DB
agl sync --status                             # Check sync status
```

---

## System

```bash
agl doctor                                    # Run diagnostics
agl where                                     # Show workspace location
agl config list                               # Show all config
agl config get id.prefix                      # Get specific value
agl config set defaults.priority=1            # Set value
agl version                                   # Show version
agl upgrade                                   # Self-update (if enabled)
```

---

## JSON Output Examples

```bash
# Get first ready issue
agl ready --json | jq '.[0]'

# Filter high priority
agl list --json | jq '.issues[] | select(.priority <= 1)'

# Get specific issue field
agl show <id> --json | jq '.[0].title'

# Count open issues by type
agl list --status open --json | jq '.issues | group_by(.type) | map({type: .[0].type, count: length})'
```
