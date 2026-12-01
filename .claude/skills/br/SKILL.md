---
name: agl
description: >-
  Official skill for agent_ledger (`agl`), a local-first, dependency-aware issue
  tracker for AI agents. Use when creating issues, triaging backlogs, managing
  dependencies, finding ready work, updating status, or syncing to git via JSONL.
license: MIT
domain: project-management
role: specialist
scope: operations
output-format: commands
triggers:
  - agl
  - beads
  - agent_ledger
  - issue tracker
  - issue triage
  - backlog
  - dependencies
  - ready work
metadata:
  author: Dicklesworthstone
  version: 1.0.0
---

<!-- TOC: Critical Rules | Quick Workflow | Essential Commands | Dependencies | Sync | aglv Integration | Agent Mail | Troubleshooting | References -->

# agl -- Agent Ledger Issue Tracker (Official Skill)

> **Non-invasive:** agl NEVER runs git commands. Sync and commit are YOUR responsibility.

## Critical Rules for Agents

| Rule | Why |
|------|-----|
| **Binary is `agl`** | NEVER `bd` (that is the old Go version) |
| **ALWAYS use `--json`** | Structured output for parsing; `--format toon` for reduced tokens |
| **NEVER run bare `aglv`** | Blocks session in interactive TUI mode |
| **Sync is EXPLICIT** | `agl sync --flush-only` exports DB to JSONL only |
| **Git is YOUR job** | agl only touches `.beads/` -- you must `git add .beads/ && git commit` |
| **No cycles allowed** | `agl dep cycles` must return empty |
| **Resolve actor at runtime** | Use `ACTOR="${AGL_ACTOR:-assistant}"` and pass `--actor "$ACTOR"` |

## Quick Workflow

```bash
ACTOR="${AGL_ACTOR:-assistant}"

# 1. Find work
agl ready --json

# 2. Claim it
agl update --actor "$ACTOR" <id> --status in_progress

# 3. Do work...

# 4. Complete
agl close --actor "$ACTOR" <id> --reason "Implemented X"

# 5. Sync to git (EXPLICIT!)
agl sync --flush-only
git add .beads/ && git commit -m "feat: X (<id>)"
```

## Essential Commands

### Issue Lifecycle

```bash
ACTOR="${AGL_ACTOR:-assistant}"

agl init                                              # Initialize .beads/ workspace
agl create --actor "$ACTOR" "Title" -p 1 -t task      # Create issue (priority 0-4)
agl q --actor "$ACTOR" "Quick note"                   # Quick capture (ID only output)
agl show <id> --json                                  # Show issue details
agl update --actor "$ACTOR" <id> --status in_progress # Update status
agl update --actor "$ACTOR" <id> --priority 0         # Change priority
agl close --actor "$ACTOR" <id> --reason "Done"       # Close with reason
agl close --actor "$ACTOR" <id1> <id2> --reason "..."  # Close multiple at once
agl reopen --actor "$ACTOR" <id>                      # Reopen closed issue
```

### Create Options

```bash
agl create --actor "$ACTOR" "Title" \
  --priority 1 \             # 0-4 scale (0=critical, 4=backlog)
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

Bulk update (batch triage):
```bash
agl update --actor "$ACTOR" <id1> <id2> <id3> --priority 2 --add-label triage-reviewed --json
```

### Querying (always use --json for agents)

```bash
agl ready --json                      # Actionable work (no blockers)
agl list --json                       # All issues
agl list --status open --sort priority --json  # Filter and sort
agl list --priority 0-1 --json        # Filter by priority range
agl list --assignee alice --json      # Filter by assignee
agl blocked --json                    # Show blocked issues
agl search "keyword" --json           # Full-text search
agl show <id> --json                  # Issue details with dependencies
agl stale --days 30 --json            # Stale issues
agl count --by status --json          # Count with grouping
```

### Dependencies

```bash
agl dep add <child> <parent>          # child depends on parent
agl dep add <id> <depends-on> --type blocks  # Explicit block type
agl dep remove <child> <parent>       # Remove dependency
agl dep list <id> --json              # List dependencies for issue
agl dep tree <id> --json              # Show dependency tree
agl dep cycles --json                 # Find circular deps (MUST be empty!)
```

**Critical:** `agl dep cycles` must return empty. Circular dependencies break the dependency graph and make `agl ready` unreliable.

### Labels

```bash
agl label add <id> backend auth       # Add multiple labels
agl label remove <id> urgent          # Remove label
agl label list <id>                   # List issue's labels
agl label list-all                    # All labels in project
```

### Comments

```bash
ACTOR="${AGL_ACTOR:-assistant}"
agl comments add --actor "$ACTOR" <id> --message "Triage note" --json
agl comments list <id> --json
```

### Sync (EXPLICIT -- never automatic)

```bash
agl sync --flush-only                 # Export DB to JSONL (before git commit)
agl sync --import-only                # Import JSONL to DB (after git pull)
agl sync --status                     # Check sync status
```

Workflow after making changes:
```bash
agl sync --flush-only
git add .beads/ && git commit -m "Update issues"
```

Workflow after pulling:
```bash
git pull
agl sync --import-only
```

### System and Diagnostics

```bash
agl doctor                            # Full diagnostics
agl stats --json                      # Project statistics
agl config list                       # Show all configuration
agl config get id.prefix              # Get specific value
agl config set defaults.priority=1    # Set value
agl where                             # Show workspace location
agl version                           # Show version
agl upgrade                           # Self-update (if enabled)
agl lint --json                       # Lint issues for problems
```

## Priority Scale

| Priority | Meaning | Use numbers, not words |
|----------|---------|------------------------|
| 0 | Critical | Immediate action required |
| 1 | High | Important, do soon |
| 2 | Medium (default) | Normal priority |
| 3 | Low | When time permits |
| 4 | Backlog | Future consideration |

## Issue Types

`task`, `bug`, `feature`, `epic`, `question`, `docs`

## Output Formats

| Flag | Use case |
|------|----------|
| `--json` | Default for agents -- full structured data |
| `--format toon` | Token-optimized alternative for context-window-sensitive agents |
| (no flag) | Human-readable terminal output with colors |

## aglv Integration

**CRITICAL:** Never run bare `aglv` -- it launches interactive TUI and blocks.

```bash
# Always use --robot-* flags:
aglv --robot-next                      # Single top pick + claim command
aglv --robot-triage                    # Full triage with recommendations
aglv --robot-plan                      # Parallel execution tracks
aglv --robot-insights | jq '.Cycles'   # Check graph health (must be empty)
aglv --robot-priority                  # Priority misalignment detection
aglv --robot-alerts                    # Stale issues, blocking cascades
```

## Agent Mail Coordination

Use bead ID as thread_id for multi-agent coordination:

| Concept | Value |
|---------|-------|
| Mail `thread_id` | `bd-###` (the issue ID) |
| Mail subject | `[bd-###] ...` |
| File reservation `reason` | `bd-###` |
| Commit messages | Include `bd-###` for traceability |

```python
# 1. Reserve files for bead
file_reservation_paths(..., reason="bd-123")

# 2. Announce work in thread
send_message(..., thread_id="bd-123", subject="[bd-123] Starting...")

# 3. Do work...

# 4. Close bead and release
agl close bd-123 --reason "Completed"
release_file_reservations(...)
```

## Session Ending Pattern

Before ending any work session:

```bash
git pull --rebase
agl sync --flush-only
git add .beads/ && git commit -m "Update issues"
git push
git status  # MUST show "up to date with origin"
```

## Standard Agent Workflow (Full)

```bash
ACTOR="${AGL_ACTOR:-assistant}"

# 1. Verify workspace
agl where
agl ready --json
agl blocked --json
agl list --status open --sort priority --json

# 2. Pick highest-priority ready work
agl show <id> --json

# 3. Claim it
agl update --actor "$ACTOR" <id> --status in_progress --claim

# 4. Do work...

# 5. Close with evidence
agl close --actor "$ACTOR" <id> --reason "Implemented X in commit abc123"

# 6. Check queue impact
agl ready --json
agl blocked --json

# 7. Sync to git
agl sync --flush-only
git add .beads/ && git commit -m "feat: X (<id>)"
git push
```

## Triage Decision Matrix

Classify each issue into exactly one category:

| Classification | Action |
|---------------|--------|
| `implemented` | Close with evidence (commit/PR/file/behavior) |
| `out-of-scope` | Close with explicit boundary reason |
| `needs-clarification` | Comment with specific unanswered questions |
| `actionable` | Keep open, correct status/priority/labels/deps |

During large triage efforts, checkpoint every few updates:
```bash
agl ready --json
agl blocked --json
```

## Anti-Patterns

- Running `agl sync` without `--flush-only` or `--import-only`
- Forgetting sync before git commit
- Creating circular dependencies
- Running bare `aglv` (blocks session)
- Assuming auto-commit behavior (agl NEVER auto-commits)
- Inventing evidence for closure -- if unsure, comment instead
- Modifying unrelated issues during triage
- Adding speculative dependencies

## Storage Layout

```
.beads/
  beads.db        # SQLite database (primary storage)
  beads.db-shm    # SQLite shared memory (WAL mode)
  beads.db-wal    # SQLite write-ahead log
  issues.jsonl    # JSONL export (for git)
  config.yaml     # Project configuration
  metadata.json   # Workspace metadata
```

## Troubleshooting

```bash
agl doctor                    # Full diagnostics
agl dep cycles                # Must be empty
agl config list               # Check settings
which agl                     # Verify agl is installed
```

**"Database locked"**: Check for other `agl` processes with `pgrep -f "agl "`.

**Worktree error** (`'main' is already checked out`):
```bash
git branch beads-sync main
agl config set sync.branch beads-sync
```

**Verbose debugging:**
```bash
agl -v list                   # Verbose
agl -vv list                  # Debug
RUST_LOG=debug agl list       # Detailed trace logs
```

## References

| Topic | File |
|-------|------|
| Command cookbook | [references/COMMANDS.md](references/COMMANDS.md) |
| Configuration details | [references/CONFIG.md](references/CONFIG.md) |
| Troubleshooting guide | [references/TROUBLESHOOTING.md](references/TROUBLESHOOTING.md) |
| Multi-agent integration | [references/INTEGRATION.md](references/INTEGRATION.md) |
