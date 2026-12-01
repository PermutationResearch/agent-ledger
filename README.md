# Agent Ledger (agl)

<!-- rebrand:keep -->
> **Agent Ledger is a fork of [beads_rust](https://github.com/Dicklesworthstone/beads_rust) by Jeffrey Emanuel.**
> Only names differ from upstream: the `br` command is `agl`, the `beads_rust` crate is `agent_ledger`, and `BR_*` environment variables are `AGL_*`. The on-disk format is unchanged, so existing `.beads/` workspaces work as they are.
> The documentation below is upstream's with those names substituted; first-person passages are the upstream author's.
> Licence: MIT with the OpenAI/Anthropic rider, unchanged. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
<!-- /rebrand:keep -->

<div align="center">
  <img src="docs/assets/br_illustration.webp" alt="agl - Fast, non-invasive issue tracker for git repositories" width="600">
</div>

<div align="center">

[![License: MIT](https://img.shields.io/badge/License-MIT%2BOpenAI%2FAnthropic%20Rider-blue.svg)](./LICENSE)
[![Rust](https://img.shields.io/badge/rust-nightly-orange.svg)](https://www.rust-lang.org/)
[![SQLite](https://img.shields.io/badge/storage-SQLite-green.svg)](https://www.sqlite.org/)

</div>

A local-first task ledger for AI agents: issues, dependencies and ready-work queries stored in SQLite and JSONL next to the code. A Rust port of Steve Yegge's [beads](https://github.com/steveyegge/beads).

[Quick Start](#quick-start) | [Commands](#commands) | [Configuration](#configuration) | [VCS Integration](#vcs-integration) | [FAQ](#faq)

<div align="center">
<h3>Quick Install</h3>

```bash
curl -fsSL "https://raw.githubusercontent.com/PermutationResearch/agent-ledger/main/install.sh?$(date +%s)" | bash
```

<p><em>Works on Linux, macOS, and Windows (WSL). Auto-detects your platform and downloads the right binary.</em></p>

<p><em>Useful install flags: <code>--skip-skills</code> to skip all Claude Code / Codex skills, or <code>--with-migration-skill</code> to also install the bd-to-br-migration skill (skipped by default; only needed when moving off classic <code>bd</code>).</em></p>
</div>

---

## Why the upstream project exists

<!-- rebrand:keep -->
_From the beads_rust README, unchanged. `br` there is `agl` here._

I (Jeffrey Emanuel) LOVE [Steve Yegge's Beads project](https://github.com/steveyegge/beads). Discovering it and seeing how well it worked together with my [MCP Agent Mail](https://github.com/Dicklesworthstone/mcp_agent_mail) was a truly transformative moment in my development workflows and professional life. This quickly also led to [beads_viewer (bv)](https://github.com/Dicklesworthstone/beads_viewer), which added another layer of analysis to beads that gives swarms of agents the insight into what beads they should work on next to de-bottleneck the development process and increase velocity. I'm very grateful for finding beads when I did and to Steve for making it.

At this point, my [Agent Flywheel](http://agent-flywheel.com/tldr) System is built around beads operating in a specific way. As Steve continues evolving beads toward [GasTown](https://github.com/steveyegge/gastown) and beyond, our use cases have naturally diverged. The hybrid SQLite + JSONL-git architecture that I built my tooling around (and independently mirrored in MCP Agent Mail) is being replaced with approaches better suited to Steve's vision.

Rather than ask Steve to maintain a legacy mode for my niche use case, I created this Rust port that freezes the "classic beads" architecture I depend on. The command is `br` to distinguish it from the original `bd`.

**This isn't a criticism of beads**; Steve's taking it in exciting directions. It's simply that my tooling needs a stable snapshot of the architecture I built around, and maintaining my own fork is the right solution for that. Steve has given his full endorsement of this project.

<!-- /rebrand:keep -->

---

## TL;DR

### The Problem

You need to track issues for your project, but:
- **GitHub/GitLab Issues** require internet, fragment context from code, and don't work offline
- **TODO comments** get lost, have no status tracking, and can't express dependencies
- **External tools** (Jira, Linear) add overhead, require context switching, and cost money

### The Solution

**agl** is a local-first issue tracker that stores issues in SQLite with JSONL export for git-friendly collaboration. It provides dependency-aware issue tracking, machine-readable output, sync/recovery tooling, and agent-friendly workflows without leaving your repository.

```bash
agl init                              # Initialize in your repo
agl create "Fix login timeout" -p 1   # Create high-priority issue
agl ready                             # See what's actionable
agl coordination status --json        # Inspect hidden in-progress claims
agl close br-abc123                   # Close when done; JSONL auto-flushes by default
agl sync --flush-only                 # Optional final export check before git commit
```

### Why agl?

| Feature | agl | GitHub Issues | Jira | TODO comments |
|---------|-----|---------------|------|---------------|
| Works offline | **Yes** | No | No | Yes |
| Lives in repo | **Yes** | No | No | Yes |
| Tracks dependencies | **Yes** | Limited | Yes | No |
| Zero cost | **Yes** | Free tier | No | Yes |
| No account required | **Yes** | No | No | Yes |
| Machine-readable | **Yes** (`--json`) | API only | API only | No |
| Git-friendly sync | **Yes** (JSONL) | N/A | N/A | N/A |
| Non-invasive | **Yes** | N/A | N/A | Yes |
| AI agent integration | **Yes** | Limited | Limited | No |

---

## Quick Example

```bash
# Initialize agl in your project
cd my-project
agl init

# Add agent instructions to AGENTS.md (creates file if needed)
agl agents --add --force

# Create issues with priority (0=critical, 4=backlog)
agl create "Implement user auth" --type feature --priority 1
# Created: br-7f3a2c

agl create "Set up database schema" --type task --priority 1
# Created: br-e9b1d4

# Auth depends on database schema
agl dep add br-7f3a2c br-e9b1d4

# See what's ready to work on (not blocked)
agl ready
# br-e9b1d4  P1  task     Set up database schema

# Claim and complete work
agl update br-e9b1d4 --status in_progress
agl close br-e9b1d4 --reason "Schema implemented"

# Now auth is unblocked
agl ready
# br-7f3a2c  P1  feature  Implement user auth

# Mutations auto-flushed JSONL by default; run an idempotent final export check
agl sync --flush-only
git add .beads/ && git commit -m "Update issues"
```

---

## Design Philosophy

### 1. Non-Invasive by Default

For normal issue tracking and sync, agl keeps its state in `.beads/` and leaves
git handoff to you. It never commits, pushes, pulls, installs hooks, or runs as a
background service.

Some explicit commands intentionally step outside that default storage boundary:
`agl agents` edits requested agent-instruction files, `agl doctor --repair` can fix
the project `.gitignore`, `agl config edit/set` updates config files,
`agl completions -o` writes shell completion files, `agl upgrade` updates the
installed binary, and git-reporting commands such as `agl changelog`, `agl
orphans`, commit-activity `agl stats`, and the explicitly requested bounded
`agl vcs-status` diagnostic inspect git state/history.

```bash
# Normal issue state lives under .beads/
ls -la .beads/
# beads.db       # SQLite database
# issues.jsonl   # Git-friendly export
# config.yaml    # Optional config
```

### 2. SQLite + JSONL Hybrid

**SQLite** for fast local queries. **JSONL** for git-friendly collaboration.

```bash
# Local: Fast queries via SQLite
agl list --priority 0-1 --status open --assignee alice

# Collaboration: JSONL merges cleanly in git
git diff .beads/issues.jsonl
# +{"id":"br-abc123","title":"New feature",...}
```

### 3. Explicit Over Implicit

Successful mutating commands update SQLite and auto-flush JSONL by default.
Normal issue commands also check for changed local JSONL and import it before
running, unless `--no-auto-import` or `sync.auto_import: false` disables that
check. This includes JSONL changed by your own git pull or merge; `agl` never
fetches those changes, commits, pushes, or pulls for you. Git inspection is
limited to explicitly requested reporting commands.

```bash
# Mutations auto-flush .beads/issues.jsonl by default
agl close br-abc123 --reason "Done"

# Re-run export after --no-auto-flush/config changes, recovery, or as a final check
agl sync --flush-only

# Import local JSONL explicitly when needed; normal issue commands check it automatically
agl sync --import-only

# Merge divergent DB and JSONL edits using the saved base snapshot
agl sync --merge

# Additively pull JSONL rows the database is missing (previewable, lossless)
agl sync --reconcile --dry-run
agl sync --reconcile
# Recover JSONL-only rows without deleting SQLite-only rows.
# Review the dry-run receipt, then bind apply to that exact plan.
plan="$(agl sync --reconcile-additive --robot)"
plan_sha256="$(printf '%s\n' "$plan" | jq -r .plan_sha256)"
agl sync --reconcile-additive --apply \
  --expect-plan-sha256 "$plan_sha256" --robot

# Rebuild SQLite from authoritative JSONL after recovery/corruption
agl sync --import-only --rebuild

# Git operations are YOUR responsibility
git add .beads/ && git commit -m "..."
```

### 4. Agent-First Design

Every command supports `--json` for AI coding agents:

```bash
agl list --json | jq '.issues[] | select(.priority <= 1)'
agl ready --json          # Structured output for agents
agl ready --brief --json  # Same rows, without the long free-text fields
agl list --json --fields id,title,status,priority   # Same rows, only these keys
agl show br-abc123 --json
agl capabilities --format json
agl capabilities --format json --command "create"
agl robot-docs guide
```

For routine operator or agent use, prefer `RUST_LOG=error agl ...` to suppress internal Rust dependency logs while preserving normal stdout/JSON output:

```bash
RUST_LOG=error agl ready --json
RUST_LOG=error agl sync --flush-only
```

### 5. Rich Terminal Output

Interactive terminals get enhanced visual output:

```bash
# Rich mode (default in TTY)
agl list           # Formatted tables with colors
agl show br-abc    # Styled panels with metadata

# Plain mode (piped or --no-color)
agl list | cat     # Clean text, no ANSI codes

# JSON mode (--json on every command; some also offer --robot for automation-oriented envelopes)
agl list --json    # Structured output for tools ({issues, total, limit, offset, has_more})
agl ready --robot  # --robot exists on: close, reopen, defer, undefer, ready, blocked, orphans,
                  # changelog, stats/status, vcs-status, sync, scheduler, dep import,
                  # gate report/list, capacity *, coordination status
```

Output mode is auto-detected:
- **Rich**: Interactive TTY with color support
- **Plain**: Piped output, `NO_COLOR`, or `TERM=dumb`
- **JSON**: Machine-readable (`--json` flag, or `AGL_OUTPUT_FORMAT=json`)
- **TOON**: Token-efficient structured output (`AGL_OUTPUT_FORMAT=toon`, or `--format toon` where a command offers it)
- **Quiet**: Minimal output (`--quiet` flag)

### 6. Focused Local Scope

agl has grown into a full CLI surface for local issue tracking: routing, recovery,
TOON/JSON schemas, MCP support, conformance checks, and sync safety tools are
all part of the current scope. The focus is still local-first operation, explicit
git/VCS handoff, and no background services installed behind your back.

Agent-facing output contracts have a focused verifier:

```bash
AGL_AGENT_CONTRACT_USE_RCH=1 ./scripts/verify-agent-contracts.sh
```

Run it before changing schema command metadata, CLI JSON/TOON output, MCP
resources/tools/prompts, README/docs examples, or `agent_baseline/` artifacts.
With `AGL_AGENT_CONTRACT_USE_RCH=1`, the script delegates each Cargo target to
`rch exec --`. The contract tests do not run git, project network calls, live
Agent Mail, MCP clients, or fixture update modes.

---

## Comparison vs Alternatives

### agl vs Original beads (Go)

| Aspect | agl (Rust) | beads (Go) |
|--------|-----------|------------|
| Git operations | **No automatic commits/pushes/pulls**; reporting commands can inspect git history | Auto-commit, hooks |
| Storage | SQLite + JSONL | Dolt/SQLite |
| Background daemon | **No** | Yes |
| Hook installation | **Manual** | Automatic |
| Binary size | ~26 MiB stripped executable, ~11 MiB compressed (v0.6.0, x86_64 Linux GNU; dynamically linked) | ~30+ MB |
| Scope | Local CLI, sync, recovery, and agent workflows | Feature-rich ecosystem |

**When to use br:** You want a stable, local-first issue tracker with explicit sync, dependency-aware planning, and machine-readable output.

**When to use beads:** You want advanced features like Linear/Jira sync, RPC daemon, automatic hooks.

Linux releases include GNU and musl targets. The v0.6.0 x86_64 GNU executable
is 27,772,512 bytes and its archive is 11,732,979 bytes; the musl executable is
26,657,512 bytes and its archive is 11,684,734 bytes. The musl executable is
statically linked; the GNU executable needs the system's glibc loader. Sizes
vary with the target, version, and enabled features. These figures were read
from the published v0.6.0 archives, whose `.sha256` sidecars both verified.

### agl vs GitHub Issues

| Aspect | agl | GitHub Issues |
|--------|-----|---------------|
| Works offline | **Yes** | No |
| Lives in repo | **Yes** | Separate |
| Dependencies | **Yes** | Workarounds |
| Custom fields | Via labels | Limited |
| Machine API | `--json` flag | REST API |
| Cost | Free | Free (limits) |

### agl vs Linear/Jira

| Aspect | agl | Linear/Jira |
|--------|-----|-------------|
| Setup time | 1 command | Account + config |
| Cost | Free | $8-15/user/mo |
| Works offline | **Yes** | Limited |
| Learning curve | CLI | GUI + workflows |
| Git integration | Native | Webhooks |

---

## Installation

### Quick Install (Recommended)

```bash
curl -fsSL "https://raw.githubusercontent.com/PermutationResearch/agent-ledger/main/install.sh?$(date +%s)" | bash
```

### Homebrew (macOS and Linux)

```bash
brew install dicklesworthstone/tap/br
```

The formula installs the release binary and shell completions. Linux uses the
static musl build.

### Scoop (Windows)

```powershell
scoop bucket add dicklesworthstone https://github.com/Dicklesworthstone/scoop-bucket
scoop install dicklesworthstone/br
```

### From Source

```bash
# Requires Rust nightly
git clone https://github.com/PermutationResearch/agent-ledger.git
cd agent_ledger
cargo build --release
./target/release/br --help

# Or install globally
cargo install --path . --locked
```

### Cargo Install

Install the published release from crates.io with the pinned nightly toolchain:

```bash
rustup toolchain install nightly-2026-08-31 --profile minimal
cargo +nightly-2026-08-31 install agent_ledger --locked
```

To install the development version from GitHub:

```bash
cargo +nightly-2026-08-31 install --git https://github.com/PermutationResearch/agent-ledger.git agent_ledger --locked
```

The explicit `agent_ledger` package selector avoids ambiguity with the
repository's fuzz package. `--locked` makes Cargo use the dependency versions
validated against the repository's pinned nightly toolchain.

> **Note:** `cargo install` places binaries in `~/.cargo/bin/`, while the install script uses `~/.local/bin/`. If you have both in PATH, ensure the desired location has higher priority to avoid running an outdated version. Run `which agl` to verify which binary is active.

### Claude Code Plugin (agent instructions)

The official `agl` skill ships as a Claude Code plugin, so agents get the
workflow rules without you copying `SKILL.md` around:

```bash
/plugin marketplace add PermutationResearch/agent-ledger
/plugin install beads@agent-ledger
```

The plugin installs **agent instructions only** — it does not install the `agl`
binary, so pair it with one of the install methods above. The optional
`bd-to-br-migration` skill stays opt-in and is not part of the plugin; install
it with `install.sh --with-migration-skill` if you are still migrating from
`bd`. Codex users keep using `install.sh`, which writes the same skill into
`${CODEX_HOME:-~/.codex}/skills`.

### Disable Self-Update

```bash
# Build without self-update feature
cargo build --release --no-default-features

# Or install without it
cargo +nightly-2026-08-31 install --git https://github.com/PermutationResearch/agent-ledger.git agent_ledger --locked --no-default-features
```

### Enable MCP Server Support

`agl serve` is optional and is not built by the default feature set. Build with
the `mcp` feature when you want an AI agent to talk to `agl` over the Model
Context Protocol instead of shelling out to CLI commands.

```bash
cargo build --release --features mcp

# Or install globally with MCP support
cargo +nightly-2026-08-31 install --git https://github.com/PermutationResearch/agent-ledger.git agent_ledger --locked --features mcp
```

Run it from an initialized beads workspace:

```bash
RUST_LOG=error agl serve --actor codex
```

The server uses MCP over stdio. It is launched by an MCP client, does not listen
on a network port, and uses the same SQLite database, JSONL export path, write
locks, audit events, and sync safety model as the normal CLI. It does not run
git. Use shell/JSON
commands for simple scripts; use MCP when an agent benefits from discoverable
tools, resources, prompts, and structured recovery hints. MCP clients can read
`beads://coordination/status` for the same `br.coordination.v1` stale-claim
evidence shape as `agl coordination status --json`; use the CLI snapshot flags
when Agent Mail reservation or liveness evidence is required.

The MCP tool surface is `list_issues`, `show_issue`, `create_issue`,
`update_issue`, `close_issue`, `manage_dependencies`, and `project_overview`.
`create_issue` accepts an optional `status` for a single issue or each item in
`issues[]`; it defaults to `open`, as the CLI does. Projects whose workflow
requires a different initial state can pass that state explicitly, such as
`{"title":"Investigate the failure","status":"draft"}`. A configured
`workflow.entry_routes` rule also works through MCP when the request supplies
its matching label and an existing `parent`. Status vocabulary, initial
admission, provenance, and capacity are enforced by the same storage transaction
as CLI creation, and each successful result reports the actual created status.

The resource surface is `beads://project/info`, `beads://issue/{id}`,
`beads://schema`, `beads://labels`, `beads://issues/ready`,
`beads://issues/blocked`, `beads://issues/in_progress`,
`beads://coordination/status`, `beads://issues/deferred`,
`beads://issues/bottlenecks`, `beads://graph/health`, and
`beads://events/recent`.

### Verify Installation

```bash
agl --version
# agl 0.7.6
```

### Verify Release Signatures

Release archives from v0.4.1 onward ship a `.minisig` sidecar signed with
the current `agl` release key (minisign key ID `36B847D11BA5A0D0`):

```bash
minisign -Vm br-<version>-<platform>.tar.gz \
  -P 'RWTQoKUb0Ue4NsqTpPWnABCrIU0+m25zsMlbv6UcRClQ7jmRP3A7NmTB'
```

Every asset also has a mandatory `.sha256` sidecar, which the install
script verifies automatically.

> **Key history:** v0.4.0 used the one-release key
> `RWS7nGFfBYC+MWeZLEaowkjNi77w5FEOk49fEhX2jZ6gpd9uQ4vzVIrF` (key ID
> `31BE80055F619CBB`). v0.4.1 moved to the recoverable DSR key shown above,
> but its release documentation did not record that rotation. From v0.5.1,
> the current key is installed in the DSR release path and verified before
> upload. Releases before v0.4.0 either shipped no
> `.minisig` or used an unrecoverable CI-era key; treat those signatures as
> unverifiable (see GitHub #411).

---

## Quick Start

### 1. Initialize in Your Project

```bash
cd my-project
agl init
# Initialized beads workspace in .beads/
```

For automation, `agl init --json` returns an initialization receipt with the
resolved workspace and database paths, the stored prefix, and each file's
outcome (`created`, `updated`, or `existing`). `agl schema all --format json`
includes its `InitResult` schema.

### 2. Create Your First Issue

```bash
agl create "Fix login timeout bug" \
  --type bug \
  --priority 1 \
  --description "Users report login times out after 30 seconds"
# Created: br-a1b2c3
```

### 3. Add Labels

```bash
agl label add br-a1b2c3 backend auth
```

### 4. Check Ready Work

```bash
agl ready
# Shows issues that are open, not blocked, not deferred
```

### 5. Claim and Work

```bash
agl update br-a1b2c3 --status in_progress --assignee "$(git config user.email)"
```

### 6. Close When Done

```bash
agl close br-a1b2c3 --reason "Increased timeout to 60s, added retry logic"
```

### 7. Sync to Git

```bash
agl sync --flush-only        # Idempotent final JSONL export check
git add .beads/             # Stage changes
git commit -m "Fix: login timeout (br-a1b2c3)"
```

---

## Commands

### Issue Lifecycle

| Command | Description | Example |
|---------|-------------|---------|
| `init` | Initialize workspace | `agl init` |
| `create` | Create issue | `agl create "Title" -p 1 --type bug` |
| `q` | Quick capture (ID only) | `agl q "Fix typo"` |
| `show` | Show issue details | `agl show br-abc123` |
| `update` | Update issue | `agl update br-abc123 --priority 0` |
| `close` | Close issue | `agl close br-abc123 --reason "Done"` |
| `reopen` | Reopen closed issue | `agl reopen br-abc123` |
| `delete` | Delete issue (tombstone) | `agl delete br-abc123` |
| `defer` | Schedule issue for later | `agl defer br-abc123 --until tomorrow` |
| `undefer` | Make deferred issue ready again | `agl undefer br-abc123` |

### Querying

| Command | Description | Example |
|---------|-------------|---------|
| `list` | List issues | `agl list --status open --priority 0-1` |
| `list --tree` | Group children under their parents with tree connectors | `agl list --tree` |
| `list --fields` | Select which keys appear in each JSON/TOON row (columns only, never rows) | `agl list --json --fields id,title,priority` |
| `ready` | Actionable work | `agl ready` |
| `ready --brief` | Actionable work without long free-text fields (for agents selecting work) | `agl ready --brief --json` |
| `blocked` | Blocked issues | `agl blocked --json \| jq '.issues[]'` |
| `search` | Full-text search | `agl search "authentication"` |
| `stale` | Stale issues | `agl stale --days 30` |
| `coordination status` | Hidden in-progress claim diagnosis | `agl coordination status --json` |
| `count` | Count with grouping | `agl count --by status` |
| `query save` | Save the current filter set under a name | `agl query save mine --status open --assignee alice` |
| `query run` | Run a saved query (extra filters override the saved ones) | `agl query run mine --priority 0-1` |
| `query list` / `query delete` | List or delete saved queries | `agl query delete mine` |

### Dependencies

| Command | Description | Example |
|---------|-------------|---------|
| `dep add` | Add dependency | `agl dep add br-child br-parent` |
| `dep import` | Bulk import dependency JSONL | `agl dep import edges.jsonl --robot` |
| `dep remove` | Remove one dependency type | `agl dep remove br-child br-parent --type blocks` |
| `dep list` | List dependencies | `agl dep list br-abc123` |
| `dep tree` | Dependency tree | `agl dep tree br-abc123` |
| `dep cycles` | Find cycles | `agl dep cycles` |

Different relationship types can connect the same two issues. Removing a
dependency without `--type` succeeds only when that pair has a single type;
otherwise specify the type to preserve the other relationships.

Existing trackers need an explicit `agl doctor migrate-schema plan` and reviewed
`apply` to reach schema 19. The migration supports canonical schemas 13–18 and
one strictly checked legacy schema-15 layout, preserving parallel typed edges.
See the [migration reference](docs/CLI_REFERENCE.md#doctor) for eligibility and undo.

### Labels

| Command | Description | Example |
|---------|-------------|---------|
| `label add` | Add labels | `agl label add br-abc123 backend urgent` |
| `label remove` | Remove label | `agl label remove br-abc123 urgent` |
| `label list` | List issue labels | `agl label list br-abc123` |
| `label list-all` | All labels in project | `agl label list-all` |
| `label rename` | Rename a label on every issue that carries it | `agl label rename backend platform` |

### Comments

| Command | Description | Example |
|---------|-------------|---------|
| `comments add` | Add comment | `agl comments add br-abc123 "Found root cause"` |
| `comments list` | List comments | `agl comments list br-abc123` |

### Planning & Reporting

| Command | Description | Example |
|---------|-------------|---------|
| `epic` | Manage epic rollups | `agl epic status --eligible-only` |
| `graph` | Show what an issue unblocks (its dependents) | `agl graph br-abc123` |
| `graph --dependencies` | Show what is blocking an issue | `agl graph br-abc123 --dependencies` |
| `lint` | Check issues for missing template sections | `agl lint --status all` |
| `orphans` | List open issues referenced in commits | `agl orphans` |
| `changelog` | Generate changelog from closed issues | `agl changelog --since-tag v0.1.44` |
| `history list` | List bounded local JSONL history backups | `agl history list` |
| `history diff` | Diff a backup against the current JSONL | `agl history diff issues.2026-09-01T12-00-00.jsonl` |
| `history restore` | Restore a backup (`--force` when issues.jsonl exists) | `agl history restore issues.2026-09-01T12-00-00.jsonl --force` |
| `history prune` | Prune old backups | `agl history prune --max-bytes 1073741824` |
| `status` | Alias for project statistics | `agl status` |

### Agents & Tooling

| Command | Description | Example |
|---------|-------------|---------|
| `agents` | Manage AGENTS.md workflow instructions | `agl agents --add --force` |
| `audit` | Record and label agent interactions | `agl audit record --kind note` |
| `capabilities` | Describe machine-readable contracts and safety guarantees | `agl capabilities --format json` |
| `gate report` | Record a workflow gate verdict for an issue | `agl gate report br-abc123 --gate ci_green --provider ci --status pass` |
| `gate list` | Show an issue's recorded gate results | `agl gate list br-abc123 --robot` |
| `capacity exempt` | Grant an audited exemption from a status capacity | `agl capacity exempt br-abc123 --status blocked --provider lead --reason "hotfix"` |
| `scheduler` | Rank ready work for agent swarms with explainable evidence | `agl scheduler --limit 5 --robot` |
| `serve` | Run the MCP server over stdio (binaries built with `--features mcp`) | `agl serve --actor mcp` |
| `completions` | Generate shell completions | `agl completions zsh` |
| `info` | Show workspace diagnostics | `agl info` |
| `robot-docs` | Print concise docs for automation agents | `agl robot-docs guide` |
| `schema` | Emit JSON Schemas for outputs | `agl schema all --format json` |
| `vcs-status` | Explicit bounded JSONL Git visibility | `agl vcs-status --json` |
| `where` | Show active `.beads` directory | `agl where` |

### Sync & System

| Command | Description | Example |
|---------|-------------|---------|
| `sync` | Explicit DB ↔ JSONL modes | `agl sync --flush-only` |
| `sync --witness` | Read-only deterministic JSONL witness | `agl sync --witness --robot` |
| `sync --reconcile-additive` | Lossless exact-ID recovery plan/apply | `agl sync --reconcile-additive --robot` |
| `sync --migrate-source-repo-path` | Reconcile rows and normalize machine-specific source paths | `agl sync --migrate-source-repo-path --robot` |
| `doctor` | Run diagnostics | `agl doctor` |
| `doctor migrate-schema` | Plan/apply/undo an explicit receipt-bound schema upgrade | `agl doctor migrate-schema plan --json` |
| `doctor health` | Cheap one-line liveness summary; exit code is the verdict | `agl doctor health` |
| `doctor --selftest` | Run this binary through a full lifecycle in a throwaway workspace; prints a platform/filesystem receipt | `agl doctor --selftest --json` |
| `doctor --bundle` | Write a redacted incident-evidence archive (doctor/health/sync/where captures, listings, database-family hashes, table dumps); `--include-db` / `--include-jsonl` attach payloads | `agl doctor --bundle incident.tar.gz --json` |
| `doctor explain` | Expand one finding: registry entry, live observation, fixers, next commands | `agl doctor explain fm-configs-unknown-keys` |
| `doctor ls` / `doctor undo` | List repair runs; restore a run's backups | `agl doctor undo latest --dry-run` |
| `doctor capabilities` | Machine-readable doctor contract (detectors, fixers, exit codes) | `agl doctor capabilities --format json` |
| `stats` | Project statistics | `agl stats` |
| `config` | Manage config (`list`, `get`, `set`, `schema`, `delete`, `path`, `edit`) | `agl config schema` |
| `upgrade` | Self-update | `agl upgrade` |
| `version` | Show version | `agl version` |

### Global Flags

| Flag | Description |
|------|-------------|
| `--json` | JSON output (machine-readable) |
| `--quiet` / `-q` | Suppress output |
| `--verbose` / `-v` | Increase verbosity (-vv for debug) |
| `--no-color` | Disable colored output |
| `--db <path>` | Override database path |
| `--actor <name>` | Actor name recorded in the audit trail |
| `--no-auto-flush` | Skip the automatic JSONL export after a mutation |
| `--no-auto-import` | Skip the automatic import check for a newer JSONL |
| `--allow-stale` | Bypass the stale-database freshness warning |
| `--lock-timeout <ms>` | SQLite busy / write-lock wait in milliseconds |
| `--no-db` | JSONL-only mode: never open the SQLite database |
| `--no-daemon` | Accepted for classic `bd` compatibility; agl never runs a daemon |

---

## Configuration

agl uses layered configuration:

1. **CLI flags** (highest priority)
2. **Environment variables**
3. **Project config**: `.beads/config.yaml`
4. **User config**: `~/.config/beads/config.yaml`
5. **Defaults** (lowest priority)

### Example Config

```yaml
# .beads/config.yaml — the keys agl reads; `agl config schema` prints the live list
# with types and defaults, and `agl config set` warns about keys agl does not read.

# Prefix for newly created issue ids (existing ids keep theirs)
issue_prefix: "proj"

# Defaults for `agl create` when --priority / --type are not given
default_priority: 2        # 0-4 or P0-P4
default_type: "task"

# Force colored (true) or plain (false) output; unset means auto-detect
# display:
#   color: true

# Sync behavior (these are the defaults; set to false to opt out)
sync:
  auto_flush: true         # export issues.jsonl after each successful mutation
  auto_import: true        # import a newer issues.jsonl before commands run
  history_enabled: true    # keep bounded JSONL snapshots under .beads/.br_history

# Optional
# actor: "alice"           # audit actor when --actor is not given
# claim_exclusive: true    # refuse `agl update --claim` on an issue another actor holds
# lock_timeout: 5000       # write-lock wait in milliseconds
```

### Config Commands

```bash
# Show all config
agl config list

# Every key agl honors, with aliases, types, defaults, and descriptions
agl config schema

# Get a specific value
agl config get issue_prefix

# Set a value (key=value or key value); unknown keys are written but warned about
agl config set default_priority=1

# Remove a key, print the config file path, or open it in $EDITOR
agl config delete default_priority
agl config path
agl config edit
```

### Workflow Policy (`.beads/policy.yaml`)

Workflow behavior is configured separately in `.beads/policy.yaml`. One use is
defining a **configurable ready status group**: which statuses `agl ready` treats
as actionable work. By default only `open` is ready, but projects with a review
workflow can widen it so review-returned work (e.g. `rework`) resurfaces through
the same `agl ready --json` entrypoint:

```yaml
# .beads/policy.yaml
workflow:
  status_groups:
    ready:
      - open
      - rework
```

- Default (when unset): `[open]` — no change for existing repos.
- Returned issues keep their real status (`{"status":"rework"}` in `--json`).
- The `defer_until` time-gate still applies to non-`deferred` members;
  `--include-deferred` additionally surfaces `deferred` work and drops the gate.
- Under `workflow.strict: true`, the ready group must be a subset of
  `workflow.statuses` or `agl ready` rejects it with a clear error.
- `agl ready` (text/json/toon/robot) and `agl scheduler` all honor the group.

See `docs/CLI_REFERENCE.md` (the `ready` command) for full details.

The same policy file can enforce **atomic repository-level workflow capacity**.
Hard limits are checked inside the same `BEGIN IMMEDIATE` transaction that
creates an issue or changes its status, so two concurrent agents cannot both
claim the final slot:

```yaml
workflow:
  statuses: [open, in_progress, in_review, rework, closed]
  capacity:
    statuses:
      in_progress:
        hard: 3
    groups:
      active_work:
        statuses: [in_progress, in_review, rework]
        hard: 5
    admission:
      - name: drain_review_before_starting
        transitions:
          from: [open]
          to: [in_progress]
        require_below:
          statuses:
            in_review: 2
```

Individual status and named multi-status group limits allow the configured
count and reject only transitions that would exceed it. Admission thresholds
are exclusive (`count < threshold`) and can inspect a different queue before a
matching transition. Rejected multi-field updates roll back completely;
transitions that drain an already-overfull queue remain allowed. Capacity is
disabled when `workflow.capacity` is absent.

Soft thresholds admit the transition but emit actionable evidence. Human output
prints a warning; JSON and TOON preserve their legacy shape when no warning is
present and otherwise return the successful result together with a structured
`warnings` array. Multi-target `update`/`--claim`, `close`, `reopen`, `defer`,
and `undefer` operations preflight the final prospective state and commit every
status mutation for one repository in a single transaction. A capacity-neutral
swap therefore succeeds regardless of request order, while any hard-limit or
validation failure rolls back the complete repository-local batch. Each route
in a multi-repository command is an independent SQLite transaction, so an
earlier repository may already be committed if a later route fails; agl does not
claim distributed atomicity across repositories.

Workflows can also require satisfied acceptance criteria and a fresh comment
for an exact transition or every transition entering a target status. This is
enabled by `required_fields` itself and does not require strict status mode:

```yaml
workflow:
  required_fields:
    in_review:
      - transition_comment
    "in_progress -> in_review":
      - acceptance_criteria
      - transition_comment
```

Pass the request-scoped comment with `agl update --transition-comment`,
`agl close --transition-comment`, `agl defer --transition-comment`, or
`agl undefer --transition-comment`; `agl reopen --reason` is its transition
comment, and `agl epic close-eligible --transition-comment` applies one comment
to every epic in its atomic batch. A historical comment never satisfies the
rule. The prospective acceptance-criteria value must be non-empty and contain
no unchecked markdown boxes. Any failure rolls back the status, other field
updates, comments, and every sibling mutation in the repository-local batch.

Named workflow gate verdicts are likewise bound to the issue's current status
revision and an explicit target. Use `agl gate report ... --to <STATUS>` when a
gate can authorize multiple targets; the flag is optional only when the policy
has one matching target. Leaving and later re-entering review invalidates prior
passes without deleting their append-only audit history. Pre-v15 unscoped gate
rows remain visible through `agl gate list` but can never authorize a transition.

Capacity counts every matching issue by default. `workflow.capacity.counting.
hierarchy` measures occupancy across `parent-child` edges instead, so an
aggregate parent and its executable child do not each consume a slot:

```yaml
workflow:
  capacity:
    counting:
      hierarchy: leaf_work   # all | leaf_work | roots | weighted
```

Under `leaf_work` an active leaf counts one and a parent with active counted
descendants counts zero, so an epic → parent → {child, child} tree consumes
two slots rather than four; the parent starts counting once its last active
descendant leaves. `roots` counts each work stream by its highest active
ancestor, and `weighted` sums explicit `counting.weights` (per issue, then
per type, then a default), where a weight of `0` is the audited way to say a
parent carries no independent execution. Only `parent-child` edges
participate — `blocks` and `related` never affect counting — and the walk
happens inside the same transaction as admission. Under `leaf_work`/`roots`,
capacity evidence reports `counting_mode` plus `aggregate_parents_excluded`.

`agl show --json` also exposes a derived `rollup` for any issue with local
children (`{"status": "in_progress", "descendants": {...}}`), letting an epic
stay `open` while reporting that its subtree has started.

Audited issue-specific **capacity exemptions** let one named issue occupy one
named capacity without consuming a slot — the escape hatch for a long-lived
external blocker that legitimately stays in a limited status:

```yaml
workflow:
  statuses: [open, in_progress, blocked, closed]
  capacity:
    statuses:
      blocked:
        hard: 2                 # the limit a granted exemption lifts for one issue
    exemptions:
      providers: [operator]     # who may grant; empty disables granting
      require_expiry: true      # optional: every grant must carry an expiry
```

```bash
agl capacity exempt br-abc --status blocked \
  --provider operator \
  --reason "Awaiting an external regulatory decision" \
  --expires +30d
```

Grants, renewals, revocations, and observed expirations are all recorded in an
append-only audit table. Exempt issues stay visible in queue metrics, capacity
evidence reports counted and exempt totals separately, leaving the applicable
status ends the exemption, and expired exemptions count again. See
`docs/CLI_REFERENCE.md` (the `capacity` command) for full semantics.

Optional **multi-agent admission scopes** partition capacity beyond the
repository total — per acting actor, per issue assignee, per self-reported
harness (`--harness`/`AGL_HARNESS`) or session (`AGL_SESSION`), or per
subtree root over parent-child edges:

```yaml
workflow:
  capacity:
    scopes:
      actor:
        statuses:
          in_progress:
            hard: 2
      harness:
        statuses:
          in_progress:
            hard: 6
```

Every applicable scope composes with the repository limits inside the same
admission transaction; a partition with no key (e.g. no harness reported)
is simply not subject to that scope. This is cooperative admission control,
not process supervision — attribution stays self-reported. Scoped evidence
carries the partition key as `scope_key` and a
`workflow.capacity.scopes.<scope>...` policy path. Once any capacity is
configured, `agl stats` and `agl coordination status` report per-capacity
occupancy (counted/exempt/limits/remaining/state, including occupied scope
partitions) in human, JSON, and TOON output. See `docs/CLI_REFERENCE.md`
for full semantics and `docs/GH384_ACCEPTANCE_MATRIX.md` for the complete
GitHub #384 acceptance matrix.

### Environment Variables

| Variable | Description |
|----------|-------------|
| `BEADS_DIR` | Use this `.beads` directory instead of discovering one from the working directory |
| `BD_DB` / `BD_DATABASE` / `BEADS_DB` | Override database path (checked in that order) |
| `BEADS_JSONL` | Override JSONL path (requires `--allow-external-jsonl`) |
| `AGL_OUTPUT_FORMAT` | Force `json` or `toon` output for every command |
| `TOON_DEFAULT_FORMAT` | Fallback for `AGL_OUTPUT_FORMAT` |
| `TOON_STATS` | Show TOON token-savings stats |
| `NO_COLOR`, `TERM=dumb` | Plain output without ANSI codes |
| `COLUMNS` | Width used for text wrapping when the terminal size is unavailable |
| `AGL_AGENT_NAME`, `AGL_HARNESS`, `AGL_MODEL` | Default agent attribution (`--agent-name`, `--harness`, `--model`) recorded on close |
| `AGL_SESSION` | Harness session identity recorded with audit attribution |
| `AGL_INHERITED_CONTEXT` | Override `inherited_context.enabled` from config |
| `AGL_HISTORY_MAX_BYTES`, `AGL_HISTORY_MIN_INTERVAL_SECS` | Size budget and minimum spacing of JSONL history snapshots |
| `AGL_DISABLE_PARALLEL_JSONL_EXPORT` | Force the single-threaded JSONL export path |
| `AGL_DOCTOR_STALE_LOCK_THRESHOLD_SECS` | Age after which `agl doctor` reports `.write.lock` as stale (default 300) |
| `EDITOR` / `VISUAL` | Editor for `agl config edit` |
| `GITHUB_TOKEN` / `GH_TOKEN` | Authenticate the GitHub API calls made by `agl upgrade` |
| `XDG_CACHE_HOME` | Base directory for agl's cache (default `~/.cache`) |
| `BEADS_IDENTITY`, `BEADS_FLUSH_DEBOUNCE`, `BEADS_REMOTE_SYNC_INTERVAL`, `BEADS_AUTO_START_DAEMON` | Classic `bd` startup keys, read for compatibility and shown by `agl config list` |
| `RUST_LOG` | Logging level (debug, info, warn, error) |

Recommended default for normal CLI use:

```bash
export RUST_LOG=error
```

This keeps successful commands readable by suppressing low-level dependency logging. Remove or override it when debugging `agl` internals.

---

## Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                         CLI (agl)                              │
│  Commands: create, list, ready, close, sync, etc.            │
└──────────────────────────────────────────────────────────────┘
                              │
                              ▼
┌──────────────────────────────────────────────────────────────┐
│                      Storage Layer                            │
│  ┌─────────────────┐              ┌─────────────────────┐    │
│  │  SqliteStorage  │◄────────────►│  JSONL Export/Import │    │
│  │                 │   sync       │                     │    │
│  │  - WAL mode     │              │  - Atomic publish   │    │
│  │  - Dirty track  │              │  - Content hashing  │    │
│  │  - Blocked cache│              │  - Merge support    │    │
│  └────────┬────────┘              └──────────┬──────────┘    │
└───────────│──────────────────────────────────│───────────────┘
            │                                  │
            ▼                                  ▼
     .beads/beads.db                    .beads/issues.jsonl
     (Primary storage)                  (Git-friendly export)
```

### Data Flow

```
User Action                    agl Command              Storage
───────────────────────────────────────────────────────────────
Create issue        ──►      agl create        ──►    SQLite INSERT
                                              ──►    Mark dirty

Update issue        ──►      agl update        ──►    SQLite UPDATE
                                              ──►    Mark dirty

Query issues        ──►      agl list          ──►    SQLite SELECT

Export to git       ──►      agl sync --flush-only
                                              ──►    Write JSONL + clear dirty flags

Pull from git       ──►      git pull         ──►    JSONL updated
                    ──►      agl sync --import-only
                                              ──►    Merge to SQLite
```

Bare `agl sync` is intentionally refused; choose `--flush-only`, `--import-only`,
`--merge`, `--reconcile`, `--reconcile-additive`,
`--migrate-source-repo-path`, `--status`, or `--witness`
so the data direction and authority are explicit. `agl sync --status` never
probes Git; run `agl vcs-status --json` only when Git visibility is explicitly
wanted.

### Safety Model

`agl sync` uses explicit guards to preserve issue data and constrain writes:

| Guard | Implementation |
|-----------|----------------|
| Sync never executes git | No runtime `Command::new("git")` calls in `src/sync/` or `src/cli/commands/sync.rs` |
| Sync uses an allowlist for writes | Default writes stay in `.beads/`; external JSONL paths require `--allow-external-jsonl` or an explicit external DB/JSONL family and `.git/` paths are still rejected |
| Checked publication and transactions | JSONL/base/manifest publication uses checked temporary replacement; database mutations use transactions and operation-specific rollback |
| Refuse accidental issue loss on export | An empty or stale DB cannot overwrite JSONL rows it lacks unless they were explicitly purged or the operator uses `--force` |

These guards and the failure tests cover specific failure modes; they are not
a universal no-data-loss guarantee. An error after database commit or JSONL
publication can mean the operation took effect but its final verification or
durability check failed. Preserve the reported recovery evidence and inspect
the resulting state before repeating a mutation. See the
[publication contract](docs/ARCHITECTURE.md#atomic-jsonl-export-writes) for these
boundaries.

The storage engine is FrankenSQLite (pure Rust, no C SQLite). How agl contains
engine-level risk, which sidecar files belong to a database, and what must
pass before the engine is bumped are documented in
[docs/reliability/ENGINE_OPERATING_MODEL.md](docs/reliability/ENGINE_OPERATING_MODEL.md).

---

## Troubleshooting

### Error: "Database locked"

**Cause:** A competing writer holds exclusive authority, or the storage engine
remains busy beyond the configured wait. Read-only handles can share a database;
another process merely having it open does not establish the cause.

```bash
# Check for other agl processes
pgrep -f "agl "

# Inspect sync state; this diagnoses the workspace and does not release locks
agl sync --status --json
```

Write-lock waits are bounded; `--lock-timeout <ms>` changes the wait budget.
After the competing writer finishes, a pre-mutation timeout can be retried.
For automation, inspect the structured error's `retryable` field. If an error
reports that a mutation committed or publication may have occurred, inspect
the result before retrying it.

### Error: "Issue not found"

**Cause:** Issue ID doesn't exist or was deleted.

```bash
# Check if issue exists
agl list --json | jq '.issues[] | select(.id == "br-abc123")'

# Check for similar IDs
agl list | grep -i "abc"
```

### Error: "Prefix mismatch"

**Cause:** This now only applies when you explicitly ask agl to enforce or rewrite
prefixes during import. Mixed prefixes in a project are supported by default.

```bash
# Check your default creation prefix
br config get issue_prefix

# Import while rewriting IDs into your configured default prefix
br sync --import-only --rename-prefix
```

`--rename-prefix` replaces only the prefix segment and keeps the rest of each
id intact (`oldp-cargo-license-spdx-ay8` -> `newp-cargo-license-spdx-ay8`;
a doubled prefix collapses once: `oldp-oldp-x-3un` -> `newp-x-3un`). The
sync output includes a `prefix_renames` old-id -> new-id mapping so you can
fix up external references, and each old id is stashed in the issue's
`external_ref` when empty. Note: without `--force` the import is skipped when
the JSONL hash is unchanged since the last import, and a following
`agl sync --flush-only` needs `--force` to write the renamed ids back out.

If you want to preserve imported IDs exactly as-is, omit `--rename-prefix`.

### Error: "Stale database"

**Cause:** JSONL has issues that don't exist in database.

```bash
# Check sync status
agl sync --status

# Lossless recovery: preview, then additively pull the missing/newer rows
# (never deletes, never writes JSONL, preserves all audit events)
agl sync --reconcile --dry-run
agl sync --reconcile

# Force import (may lose local changes)
agl sync --import-only --force

# If JSONL is authoritative, rebuild SQLite to match it exactly
agl sync --import-only --rebuild
```

The reconcile path also repairs the "false equal" state where `agl sync
--status` reports synchronized (the stored content hash matches the file)
while the JSONL still holds rows the database never imported.

`--rebuild` is an explicit import-mode operation. It is valid only with
`--import-only`; after import it removes database entries that are absent from
JSONL, while preserving deletion tombstones used by sync.

### Error: invalid issue record in JSONL

Normal import deliberately fails closed on malformed or semantically invalid
records. For an inherited historical file that cannot be repaired by hand,
run the explicit salvage operation:

```bash
agl sync --import-only --skip-invalid-records --json
```

agl first preserves the exact original bytes in a protected
`.beads/.br_history/*pre-salvage*.jsonl` backup that automatic history rotation
does not remove. It then reports every rejected line, refuses if no valid
records would remain, conditionally publishes the validated survivor
generation, and imports that exact snapshot. Salvage is additive and cannot be
combined with `--force`, `--rebuild`, or `--rename-prefix`. If valid database
rows were represented only by rejected JSONL records, the receipt reports how
many were preserved, arms `needs_flush`, and directs you to run
`agl sync --flush-only` to restore JSONL coverage. Unresolved git conflict
markers are never skipped. Explicit history-prune commands can still remove a
protected backup, so retain it until recovery is verified.

### Reconcile portable source repository paths

`source_repo_path` is machine-local: the database keeps the absolute
workspace path for local tooling (`agl show --json`, `agl list --json`), but
`issues.jsonl` never carries it, so the committed file does not leak local
paths or churn between machines. Older JSONL rows that still carry a path
import normally and lose the field when they are next written; such a legacy
path only fills a row that has none and never replaces this machine's own
path.

To reconcile valid rows from both stores, set every row's local
`source_repo_path` to the canonical current workspace path, and strip legacy
paths from the JSONL in one step, review and apply an exact hash-bound plan:

```bash
plan="$(agl sync --migrate-source-repo-path --robot)"
plan_sha256="$(printf '%s\n' "$plan" | jq -r .plan_sha256)"
agl sync --migrate-source-repo-path --apply \
  --expect-plan-sha256 "$plan_sha256" --robot
```

The portable `source_repo` name is preserved. Apply uses the durable sync
publication receipt so an interruption after the database commit or JSONL
publication is resumed safely. Sync still does not probe Git; use
`agl vcs-status --json` separately when staged/worktree state matters.

### Sync Issues After Git Merge

```bash
# 1. Check for JSONL merge conflicts
git status .beads/

# 2. If conflicts, resolve manually then:
agl sync --import-only

# 3. If both SQLite and JSONL changed cleanly, run a three-way merge:
agl sync --merge

# 4. If database seems stale:
agl doctor
```

`agl sync --merge` uses `.beads/beads.base.jsonl`, the workspace's last local
export, as its anchor. Switching branches can bring back a JSONL that never
contained that export. A missing JSONL row therefore preserves the local issue,
even when tombstone retention is configured; an explicit JSONL tombstone still
represents deletion. `--force-jsonl` also allows a missing row to delete an
issue present in both the anchor and the database.

If the same issue changed on both sides, agl stops and asks for an explicit policy:
`--force-db` keeps the local SQLite version, `--force-jsonl` keeps the JSONL
version, and `--force` keeps the newer timestamp (local wins a tie).

The merge also reports `AmbiguousBase` when a differing external-only revision
has an older or equal timestamp than the anchor or local copy. That might be
an older export, or a legitimate edit from a machine with a slower clock.
The default merge preserves both inputs and applies no issue changes until
you resolve the ambiguity. For the known older-export case, `--force` keeps
the newer local work while accepting unrelated newer JSONL updates. Use
`--force-jsonl` only when the external version should win regardless of time.
Timestamps cannot prove ancestry; agl does not obtain one from Git.

Comments are append-only, so the merge keeps every comment either side added.
Two clones can also mint the same id for different issues (child ids such as
`<parent>.1` come from each database's own counter). The merge treats a
different `created_at` as a different issue: the earlier one keeps the id, the
other is renumbered (for example to `<parent>.2`) with its relations, and agl
prints an `ID collision` warning (`id_collisions` in `--json`). `agl sync
--import-only` refuses a JSONL that would drop a local issue this way and
points at `agl sync --merge`.

### Error: "database is busy (recovery in progress)"

**Cause:** the WAL index (`.beads/beads.db-shm`) has to be rebuilt before the
engine will read the database. Stock SQLite programs that open the tracker
(aglv, the `sqlite3` shell, Python) and agl 0.6.0 leave indexes like that; for
those, read-only commands (`--no-auto-import --no-auto-flush`, which is what aglv
runs) read a private snapshot and any ordinary command rebuilds the index, so
you should not see this error. You see it when the index is damaged in some
other way (a torn header, a truncated or overwritten file), which every command
refuses, or while another agl process is recovering the database.

```bash
# Rebuild the index; the main database, WAL and issue data are not changed
agl doctor migrate-schema recover

# Diagnose
agl doctor
```

Each rebuild keeps its pre-recovery state under
`.beads/.br_recovery/schema-migrations/<run>/recovery-before/`. When the WAL
holds no frames (the usual state after a SQLite reader), only the old index is
kept, because the main database file already holds every row and is not
changed. Otherwise the complete database family is kept. agl removes completed
recovery runs automatically once they are both outside the five newest for
that database and older than seven days. Failed or interrupted recovery runs,
and schema-migration runs (which `agl doctor migrate-schema undo` needs), are
never removed automatically.

### Command Output is Garbled

```bash
# Disable colors
agl list --no-color

# Or use JSON output
agl list --json | jq '.issues'
```

---

## Limitations

agl intentionally does **not** support:

| Feature | Reason |
|---------|--------|
| **Automatic git commits** | Non-invasive philosophy |
| **Git hook installation** | User-controlled, add manually if desired |
| **Background daemon** | Simple CLI, no processes to manage |
| **Dolt backend** | SQLite + JSONL only |
| **Linear/Jira sync** | Focused scope |
| **Web UI** | CLI-first (see agent-ledger-viewer for TUI) |
| **Automatic multi-repo sync** | Route-aware commands can target configured workspaces, but git/VCS sync remains explicit per repo |
| **Real-time collaboration** | Git-based async collaboration |

---

## FAQ

### Q: How do I integrate with agent-ledger-viewer (aglv)?

agl works seamlessly with [agent-ledger-viewer](https://github.com/PermutationResearch/agent-ledger-viewer):

```bash
# Use aglv for interactive TUI
aglv

# Use agl for CLI/scripting
agl ready --json | jq
```

### Q: Can I use agl with AI coding agents?

Yes! agl is designed for AI agent integration:

```bash
# Agents can use --json for structured output
agl list --json
agl ready --json
agl show br-abc123 --json
agl coordination status --json
agl capabilities --format json
agl capabilities --format json --command "comments add"
agl robot-docs guide

# Create issues programmatically
agl create "Title" --json  # Returns created issue as JSON
```

When `agl ready --json` is empty but `aglv --robot-next` or a human operator
suspects work is hidden behind old claims, use `agl coordination status --json`
alongside Agent Mail reservations. The command is read-only: it does not call
Agent Mail, does not run git, and never auto-reclaims a bead.

See [AGENTS.md](AGENTS.md) for the complete agent integration guide.

### Q: How do I migrate from the original beads?

agl imports classic beads JSONL. Conformance is checked against bd v0.46.0;
agl has additional fields, workflow tables, its own plain-text output, and
paginated JSON query results. Its length-prefixed content hashes deliberately
differ from classic bd hashes. Use JSONL interchange rather than assuming
the two tools can share an identical live database schema. See the
[documented conformance differences](docs/TEST_HARNESS.md#known-divergences-from-bd-0460).

```bash
# Copy your existing issues.jsonl
cp /path/to/beads/.beads/issues.jsonl .beads/

# Import into agl
agl sync --import-only
```

### Q: Why Rust instead of Go?

- **Single executable:** no language runtime, daemon, or Dolt dependency; Linux musl releases are static, while GNU releases use the system's glibc loader
- **Memory safety:** No runtime garbage collection
- **Operational fit:** The CLI, release pipeline, and agent tooling are already Rust-based
- **Personal preference:** The author's flywheel tooling is Rust-based

### Q: How do dependencies work?

```bash
# Issue A depends on Issue B (A is blocked until B is closed)
agl dep add br-A br-B

# Now br-A won't appear in `agl ready` until br-B is closed
agl ready  # Only shows br-B

# Close the blocker
agl close br-B

# Now br-A is ready
agl ready  # Shows br-A
```

### Q: How do I handle merge conflicts in JSONL?

JSONL is line-based, so conflicts are usually easy to resolve:

```bash
# After git merge with conflicts
git status .beads/issues.jsonl

# Edit to resolve (each line is one issue)
vim .beads/issues.jsonl

# Mark resolved and import
git add .beads/issues.jsonl
agl sync --import-only
```

If git merged `.beads/issues.jsonl` without textual conflict markers but both
SQLite and JSONL have independent agl changes, use the sync merge path instead:

```bash
agl sync --merge

# If agl reports semantic conflicts, choose one resolution policy:
agl sync --merge --force-db     # keep local SQLite changes
agl sync --merge --force-jsonl  # keep JSONL changes
agl sync --merge --force        # keep the newer timestamp
```

### Q: Can I customize the issue ID prefix?

Yes:

```bash
agl config set issue_prefix=myproj
# New issues: myproj-abc123
```

You can also mix multiple prefixes in the same project. The configured prefix is
the default for newly created issues, not a restriction on existing IDs.

### Q: Where is data stored?

```
.beads/
├── beads.db        # SQLite database (primary storage)
├── issues.jsonl    # JSONL export (for git)
├── config.yaml     # Project configuration
├── routes.jsonl    # Optional cross-project prefix routes
└── metadata.json   # Workspace metadata
```

### Q: Can one workspace refer to issues in another workspace?

Yes, with explicit cross-project routing. Add one JSON object per line to
`.beads/routes.jsonl`:

```jsonl
{"prefix":"api-","path":"../api"}
{"prefix":"ops-","path":"/srv/projects/ops/.beads"}
```

When an issue ID starts with a routed prefix, route-aware commands resolve that
ID against the target workspace's `.beads` directory. The path can point at a
project root or directly at a `.beads`/`_beads` directory; relative paths are
resolved from the workspace root, and town-level routing can also be discovered
from a parent with `mayor/town.json`.

Common route-aware operations include `show`, `update`, `close`, `reopen`,
`delete`, `defer`, `comments`, `label`, `dep`, `graph`, `audit`, and `lint`.
Routed mutations acquire the target workspace write lock and update the target
workspace's storage, not the caller's local database.

This is not automatic multi-repo synchronization. Routed issue operations still
do not push or pull remote repositories, copy issues between repositories, or
provide real-time collaboration. Routes are a local dispatch table for explicit
cross-workspace operations. Commit and synchronize each affected repository's
`.beads/` files through your normal VCS workflow.

External dependency status checks use explicit dependency IDs such as
`external:api:api-123` together with configured `external_projects.<name>` paths.
They let `ready`, `blocked`, `show`, `dep`, and `stats` account for blockers in
other workspaces without importing those issues into the local database.

---

## AI Agent Integration

agl is designed for AI coding agents. See [AGENTS.md](AGENTS.md) for:

- JSON output schemas
- Workflow patterns
- Integration with MCP Agent Mail
- Degraded coordination when Agent Mail is unavailable
- Robot mode flags
- Best practices

For CI and release workflow edits, use
[CI_SUPPLY_CHAIN.md](docs/CI_SUPPLY_CHAIN.md) as the canonical maintenance
policy for immutable GitHub Action pins, workflow fragment harnesses, update
audits, and required proof commands.

You can also emit machine-readable JSON Schema documents directly:

```bash
agl schema all --format json | jq '.schemas.Issue'
agl schema issue-details --format toon
```

---

## VCS Integration

Using non-git version control? See [VCS_INTEGRATION.md](docs/VCS_INTEGRATION.md) for
equivalent commands and workflows.

Quick example:

```bash
# Agent workflow
agl ready --json | jq '.[0]'           # Get top priority
agl update br-abc --status in_progress # Claim work
# ... do work ...
agl close br-abc --reason "Completed"  # Done; JSONL auto-flushes by default
agl sync --flush-only                  # Final export check before staging .beads/
```

---

## Community Projects

- [**Beads Task-Issue Tracker**](https://github.com/w3dev33/beads-task-issue-tracker) — A desktop GUI for `agl`, built with Tauri + Nuxt. Reads the same SQLite + JSONL files that `agl` produces, providing a graphical interface for browsing and managing issues.

---

## About Contributions

Please don't take this the wrong way, but I do not accept outside contributions for any of my projects. I simply don't have the mental bandwidth to review anything, and it's my name on the thing, so I'm responsible for any problems it causes; thus, the risk-reward is highly asymmetric from my perspective. I'd also have to worry about other "stakeholders," which seems unwise for tools I mostly make for myself for free. Feel free to submit issues, and even PRs if you want to illustrate a proposed fix, but know I won't merge them directly. Instead, I'll have Claude or Codex review submissions via `gh` and independently decide whether and how to address them. Bug reports in particular are welcome. Sorry if this offends, but I want to avoid wasted time and hurt feelings. I understand this isn't in sync with the prevailing open-source ethos that seeks community contributions, but it's the only way I can move at this velocity and keep my sanity.

---

## License

MIT License (with OpenAI/Anthropic Rider) — see [LICENSE](LICENSE) for details.

---

<div align="center">
  <sub>Built with Rust. Powered by SQLite. Synced with Git.</sub>
</div>
