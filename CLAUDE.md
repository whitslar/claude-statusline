# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A custom statusline script for Claude Code's `statusLine` setting. It renders a rich, configurable terminal status bar showing git info, context window usage, session cost, daily stats, and session reset timers. It reads JSON from stdin (provided by Claude Code) and outputs ANSI-formatted text.

## Files

- **`statusline`** — The main statusline script. Configured in Claude Code's `settings.json` to run from the cloned repo directory.
- **`statusline-test.sh`** — Visual test matrix that exercises all configuration combinations with sample JSON data.
- **`install.sh`** — One-line installer (`/bin/bash -c "$(curl -fsSL .../main/install.sh)"`): downloads the latest release's `claude-statusline` asset, verifies it against `SHA256SUMS`, installs to `~/.local/bin`, and asks before editing `settings.json`. It's fetched from `main`, so changes to it are live as soon as they merge; it depends on the release asset names (`claude-statusline`, `SHA256SUMS`) in `.github/workflows/release-please.yml`. Test it with `CLAUDE_STATUSLINE_BASE_URL=file://<dir>` and a throwaway `HOME`.
- **`version.txt`**, **`release-please-config.json`**, **`.release-please-manifest.json`** — release-please versioning; `.github/workflows/release-please.yml` publishes GitHub releases with artifacts.
- **`.githooks/commit-msg`** — Conventional Commits check; **`.githooks/pre-commit`** runs ShellCheck on staged scripts (enable both with `git config core.hooksPath .githooks`).
- **`.shellcheckrc`**, **`.github/workflows/lint.yml`** — ShellCheck config and the CI job that runs it on every PR (pinned version, checksum-verified).

## Command line (a stable interface)

With no arguments the script renders the status line (that's how Claude Code runs it). The flags are an interface for people and for tools such as a future companion plugin, so keep their behavior and exit codes stable (a change is a breaking change):

- `--version`, `--help`, `--config-path`
- `--init-config [--force]`: config template generated from the script's own header comments, so new options must be documented in the header block (`# CLAUDE_STATUSLINE_*: ...`) to appear in it
- `--check-update [--json]`: JSON keys `current`, `latest`, `tag`, `update_available`, `published_at`, `status`, `cooldown_days`; exit 1 if GitHub can't be reached
- `--update [vX.Y.Z] [--yes]`, `--rollback [--yes]`: exit 0 done or up to date, 1 failed or declined, 3 git clone (update with git instead); unknown options exit 2

Commands are handled before stdin is read, so they never wait for input. State lives in `~/.claude/claude-statusline/` (`$CLAUDE_CONFIG_DIR/claude-statusline/`): `config`, `autobuffer-sizes.json`, `debug.log`, `update-check`, `backups/`.

## Commits and Versioning

- Use **Conventional Commits** (`feat(scope): ...`, `fix: ...`, `docs: ...`). They drive the semver bump and CHANGELOG via release-please, so pick the type deliberately: `feat` → minor, `fix` → patch, `!`/`BREAKING CHANGE:` → major (e.g. renaming or removing a `CLAUDE_STATUSLINE_*` option).
- Don't hand-edit `version.txt`, `STATUSLINE_VERSION` (marked `x-release-please-version`), `.release-please-manifest.json` or `CHANGELOG.md` — release-please owns them.

## Branches, PRs and Releases

- `main` is protected by a GitHub ruleset: changes land only through a pull request, force-pushes and deletion are blocked, and nobody bypasses it. Never push to `main` directly, and never try to work around the ruleset (don't edit or disable it, or the repo settings, to get a change in).
- Work on a branch named after the change type, e.g. `feat/session-usage-pct`, `fix/autocompact-window`, then open a PR to `main`.
- PRs merge with **rebase merge** only, so each Conventional Commit on the branch lands on `main` as-is and gets its own changelog entry. Keep every commit on a branch a valid Conventional Commit; squash fixup commits before opening the PR.
- release-please keeps a release PR open (title like `chore(main): release 1.2.0`). Merging it publishes the GitHub release, which is public and permanent: never merge, approve or edit the release PR unless the user explicitly asks for that specific release.
- Don't create or push `v*` tags by hand; release-please tags releases. (`v1.0.0` is the one manual baseline tag.)

## Running

```bash
# Test with sample JSON piped to stdin
echo '{"model":{"display_name":"Opus 4.5"},"workspace":{"current_dir":"/Users/test/project"},"context_window":{"used_percentage":42.5,"remaining_percentage":57.5,"total_input_tokens":85000,"total_output_tokens":12000,"context_window_size":200000},"cost":{"total_cost_usd":0.42,"total_duration_ms":135000,"total_lines_added":156,"total_lines_removed":23}}' | ./statusline

# Run the full visual test matrix
./statusline-test.sh

# Test with specific env overrides
CLAUDE_STATUSLINE_COST="total_usd,duration" CLAUDE_STATUSLINE_GIT=0 ./statusline < test.json

# Debug mode (dumps raw JSON input and session timing info)
CLAUDE_STATUSLINE_DEBUG=1 ./statusline < test.json
```

## Architecture

The script follows a pipeline pattern: **read JSON → extract fields → collect data → format sections → join output**.

### Input
Reads a JSON blob from stdin containing `model`, `workspace`, `context_window`, and `cost` objects. Immediately closes stdin (`exec 0</dev/null`) to prevent subprocess consumption.

### Performance
The script runs on every status line refresh (Claude Code events plus `refreshInterval`), in every session, so subprocesses matter: each `jq`/`git` call costs ~10-20 ms and each `$(...)` subshell ~1-2 ms.
- All input fields are parsed in **one** `jq` call (`parse_input`) into `J_*` variables; read those instead of adding `jq` calls on `$input`.
- Prefer shell arithmetic and parameter expansion over `awk`/`sed`/`bc`/`cut`, and `${VL:+ label}` over `$(verbose_label ...)`.
- Git data comes from `git rev-parse` plus one `git status --porcelain=v2 --branch`; don't add per-field git commands.
- Keep the scripts **ShellCheck-clean** (`shellcheck statusline statusline-test.sh .githooks/*`). Fix findings; disable one only inline, with a comment giving the reason. The scripts must also stay bash 3.2 compatible (macOS `/bin/bash`): no associative arrays, `mapfile`, `${var,,}` or `EPOCHSECONDS`.
- When changing output, compare before/after on fixed inputs with `CLAUDE_STATUSLINE_DEBUG_TIME` set, so timers are deterministic.

### Configuration
All behavior is driven by `CLAUDE_STATUSLINE_*` environment variables. Each feature section (git, context, cost, daily, session) has a corresponding env var that accepts either `0` (disabled) or a comma-separated list of display options. See the header block in `statusline` (lines 9-41) for the full reference.

### Section Pipeline
Each section has a `format_*` function that returns empty string when disabled:
- **Git** (`format_git_info`) — Runs git commands, caches results per-repo in `$TMPDIR/claude-statusline-cache/` with configurable TTL
- **Context Usage** (`format_context_usage`) — Token counts and percentages from the JSON input
- **Context Remaining** (`format_context_remaining`) — Separate section with optional autocompact buffer adjustment (subtracts `AUTOCOMPACT_BUFFER` tokens from effective window)
- **Cost** (`format_cost`) — Session cost, duration, lines changed from JSON
- **Daily Stats** (`format_daily_stats`) — Reads from `~/.claude/stats-cache.json`, cached with its own TTL
- **Session Timer** (`format_session_usage`) — Parses `.jsonl` files in `~/.claude/projects/` to find last activity timestamp, calculates time until 5-hour session window expires

### Caching Strategy
Three independent caches in `$TMPDIR/claude-statusline-cache/`:
- Git data: per-repo file keyed by md5 of repo path, default 5s TTL
- Daily stats: single file, default 60s TTL
- Session stats: single file, default 30s TTL

### Usage Cache
`write_usage_cache` (opt-in, `CLAUDE_STATUSLINE_USAGE_CACHE=1`) saves rate-limit usage to `~/.claude/statusline/.usage-cache.json` for other tools. The path and keys (`sevenDay`, `sevenDayResets`, `fiveHour`, `fiveHourResets`; percentages and Unix ms) are what Power Tools' Agent Usage reads, so don't rename them. It writes only when the session's `total_api_duration_ms` has moved, so idle sessions don't put old values back.

### Output Assembly
Non-empty sections are joined with ` | ` separators. Colors use standard ANSI escape codes (no 256-color or truecolor), icons use Nerd Font glyphs with ASCII fallbacks when `ICONS=0`.

## Key Design Decisions

- The `CONTEXT_REMAINING` section is separate from `CONTEXT_USAGE` to allow independent autocompact-aware calculations (controlled by `CONTEXT_REMAINING_USE_AUTOCOMPACT`)
- Session timer matches the Ruby `statusline.rb` logic: 5-hour windows starting at the rounded hour of the most recent activity
- Timestamps in `.jsonl` files are UTC; `parse_timestamp` uses `TZ=UTC` on macOS to avoid local timezone offset errors
- `stat` commands have macOS (`-f %m`) and Linux (`-c %Y`) fallbacks throughout
