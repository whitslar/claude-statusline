# Claude Code Statusline

A configurable statusline script for [Claude Code](https://claude.ai/code) that displays git status, context window usage, session cost, daily stats, and session reset timers in your terminal.

![Claude Code Statusline](screenshot.png)

![Claude Code Statusline in action](screenshot-2.png)

## Prerequisites

- **bash** and **jq** (used to parse JSON input from Claude Code)
- **A Nerd Font** (optional) — icons use [Nerd Font](https://www.nerdfonts.com/) glyphs by default. If you don't have one installed, set `CLAUDE_STATUSLINE_ICONS=0` to use ASCII fallbacks (see [Disabling Icons](#disabling-icons) below).

## Installation

Requires `bash`, `jq` and `curl`.

### Quick install

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/whitslar/claude-statusline/main/install.sh)"
```

The [installer](install.sh) downloads the latest release, verifies it against the release's `SHA256SUMS` (nothing is installed on a mismatch), installs it to `~/.local/bin/claude-statusline`, and asks before pointing the `statusLine` setting in `~/.claude/settings.json` at it. It backs up your settings first and keeps your other settings. Run it again to update.

It reads a few environment variables, set before `/bin/bash`:

| Variable | Default | |
|---|---|---|
| `CLAUDE_STATUSLINE_VERSION` | `latest` | Release tag to install, e.g. `v2.0.0` |
| `CLAUDE_STATUSLINE_INSTALL_DIR` | `~/.local/bin` | Where to install |
| `CLAUDE_STATUSLINE_CONFIGURE` | ask | `yes` to update `settings.json` without asking, `no` to leave it alone |
| `CLAUDE_CONFIG_DIR` | `~/.claude` | Claude Code's config directory |

To read the installer before running it (a good habit with any `curl`-based installer), open [install.sh](install.sh), or install by hand as below.

### Manual install from a release

Each [release](https://github.com/whitslar/claude-statusline/releases) has the script as a single file, `claude-statusline`, and a `SHA256SUMS` file to verify it. This does what the installer does, step by step, except for editing your settings:

```bash
cd "$(mktemp -d)"
curl -fsSLO https://github.com/whitslar/claude-statusline/releases/latest/download/claude-statusline
curl -fsSLO https://github.com/whitslar/claude-statusline/releases/latest/download/SHA256SUMS
grep ' claude-statusline$' SHA256SUMS | shasum -a 256 -c -   # must print "claude-statusline: OK"
mkdir -p ~/.local/bin && install -m 0755 claude-statusline ~/.local/bin/claude-statusline
~/.local/bin/claude-statusline --version
```

On Linux without `shasum`, use `sha256sum -c -` in the check. To install a specific version instead of the latest, replace `latest/download` with `download/<tag>`, e.g. `download/v2.0.0`. `claude-statusline --check-update` checks for a newer release right away (`--json` for scripts). **To update**, run the same commands again. Release notes are in [`CHANGELOG.md`](CHANGELOG.md) and on each release.

### Updating

A release install can update itself:

```bash
claude-statusline --check-update     # is there a newer release? (--json for scripts)
claude-statusline --update           # back up, download, verify, and install it
claude-statusline --rollback         # go back to the version before the last update
```

`--update` installs the newest release that's at least 7 days old (see `CLAUDE_STATUSLINE_UPDATE_COOLDOWN_DAYS`), or a version you name (`--update v2.1.0`). It verifies the download against the release's `SHA256SUMS` and checks the new file reports the expected version before touching anything. It then backs up the current program and the files in `~/.claude/claude-statusline/` to `~/.claude/claude-statusline/backups/` (the last 5 are kept) and swaps in the new version in a single step. It asks first; `--yes` skips the question. `--rollback` restores the most recent backup, after backing up the current version, so running it again swaps back.

Re-running the installer also updates. A git clone is updated with `git pull` instead: `--update` and `--rollback` say so and exit with code 3.

### Clone the repository

Use this to follow the latest changes on `main` or to contribute:

```bash
git clone https://github.com/whitslar/claude-statusline.git ~/claude-statusline
~/claude-statusline/statusline --version
```

**To update**, run `git -C ~/claude-statusline pull`. To stay on a release, check out its tag instead, e.g. `git -C ~/claude-statusline checkout v2.0.0`.

### Configure Claude Code

1. The quick install does this for you if you say yes. Otherwise, open (or create) `~/.claude/settings.json` and add a `statusLine` pointing at where you installed the script:

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "~/.local/bin/claude-statusline",
       "refreshInterval": 30
     }
   }
   ```

   If you cloned the repository, use `"command": "~/claude-statusline/statusline"`.

   `refreshInterval` (seconds) re-runs the script on a timer as well as on Claude Code's events. Without it, countdowns (rate-limit resets, prompt cache) stop updating while the session is idle. Lower it for more precise countdowns, or leave it out to update only on events.

2. Restart Claude Code (Ctrl+C in a Claude Code CLI session). The statusline should appear at the bottom of your terminal.

Options are set by putting `CLAUDE_STATUSLINE_*` variables in front of the command; see [Configuration](#configuration). The examples below use the clone path, `~/claude-statusline/statusline`; use `~/.local/bin/claude-statusline` instead if you installed a release.

## Disabling Icons

If you don't have a Nerd Font installed, the default icons will render as missing-glyph boxes. Disable them by prepending the environment variable to the command in your `settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "CLAUDE_STATUSLINE_ICONS=0 ~/claude-statusline/statusline"
  }
}
```

This switches all icons to plain ASCII characters (e.g., `^`/`v` for ahead/behind, `S` for staged, `M` for modified, `[====]` for battery).

## Configuration

Every option is a `CLAUDE_STATUSLINE_*` setting (listed under [Environment Variables](#environment-variables)). Set them in a config file, as environment variables in the `statusLine` command, or both.

### Files

Everything the script keeps between runs lives in one folder next to Claude Code's settings, `~/.claude/claude-statusline/` (or `$CLAUDE_CONFIG_DIR/claude-statusline/`), so backing up or syncing `~/.claude` covers it:

| File | |
|---|---|
| `config` | Your settings (optional, see below) |
| `autobuffer-sizes.json` | Autocompact buffer size detected for each model |
| `debug.log` | Debug output, when `CLAUDE_STATUSLINE_DEBUG` is on |
| `update-check` | Result of the last update check |

Short-lived caches (git status, session timing) stay in the system temp folder. Older versions kept `autobuffer-sizes.json` and `statusline-debug.log` directly in `~/.claude`; the buffer sizes are copied into the new folder on first run, and the old files can be deleted.

### Config file

The config file lives at `~/.claude/claude-statusline/config`, next to Claude Code's own settings, so it's backed up and synced along with them. Create it with every option listed and commented out:

```bash
claude-statusline --init-config            # or ~/claude-statusline/statusline --init-config
```

Then set options one per line:

```bash
CLAUDE_STATUSLINE_WEEKLY=1
CLAUDE_STATUSLINE_PLAN=title
CLAUDE_STATUSLINE_GIT=branch,ahead_behind,dirty
```

The file is read as plain `NAME=value` lines and never run as a script, so a typo can't execute anything; only `CLAUDE_STATUSLINE_*` names are used. Changes apply on the next refresh. `--init-config --force` rewrites it from the current version's options (keeping a backup), and `--config-path` prints its location. Set `CLAUDE_STATUSLINE_CONFIG` to use a different file.

### Environment variables in settings.json

Options can also be prepended to the command in `settings.json`; these override the config file. Set any combination by separating them with spaces:

```json
{
  "statusLine": {
    "type": "command",
    "command": "CLAUDE_STATUSLINE_ICONS=0 CLAUDE_STATUSLINE_COST=\"total_usd,duration\" CLAUDE_STATUSLINE_DAILY=\"messages,sessions\" ~/claude-statusline/statusline"
  }
}
```

### Environment Variables

Every option, for the config file or the command line:

| Variable | Default | Description |
|---|---|---|
| `CLAUDE_STATUSLINE_COLORS` | `1` | `1` = ANSI colors enabled, `0` = plain text |
| `CLAUDE_STATUSLINE_ICONS` | `1` | `1` = Nerd Font icons, `0` = ASCII fallbacks |
| `CLAUDE_STATUSLINE_VERBOSE` | `1` | `1` = show labels like "left", "until compact", `0` = hide |
| `CLAUDE_STATUSLINE_GIT` | `branch,ahead_behind,staged,modified,add_remove,stash` | Comma-separated list or `0` to disable. Options: `branch`, `ahead_behind`, `staged`, `modified`, `untracked`, `stash`, `dirty`, `hash`, `add_remove` |
| `CLAUDE_STATUSLINE_CONTEXT_USAGE` | `tokens_fraction` | Comma-separated list or `0`. Options: `battery_icon`, `pct_remaining`, `pct_used`, `tokens_fraction`, `tokens_remaining`, `tokens_until_autocompact`, `tokens_used`, `context_size` |
| `CLAUDE_STATUSLINE_CONTEXT_REMAINING` | `battery_icon,pct_remaining` | Comma-separated list or `0`. Options: `battery_icon`, `pct_remaining`, `tokens_remaining`, `tokens_fraction` |
| `CLAUDE_STATUSLINE_CONTEXT_REMAINING_USE_AUTOCOMPACT` | `1` | `1` = measure remaining context up to the auto-compact point (auto-compact window minus buffer), `0` = raw values against the full context window |
| `CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER` | auto-detected | Override auto-detected autocompact buffer (tokens). Set to `0` to disable buffer adjustment |
| `CLAUDE_STATUSLINE_COST` | `1` | Comma-separated list or `0`. Options: `total_usd`, `duration`, `lines_added`, `lines_removed`, `lines_changed` |
| `CLAUDE_STATUSLINE_DAILY` | `0` (disabled) | Comma-separated list or `0`. Options: `messages`, `sessions`, `tokens`, `tools`. Reads from `~/.claude/stats-cache.json` |
| `CLAUDE_STATUSLINE_SESSION` | `timer,pct` | 5-hour usage window, shown as `󰔟 1h23m 24%`. Comma-separated list, `1` for the default, or `0` to hide. Options: `timer` (countdown to reset; exact from `rate_limits.five_hour.resets_at` when available. Hidden when Claude Code sends `rate_limits` without a `five_hour` window, since no 5-hour limit applies to the account; with no `rate_limits` at all, e.g. API key users, it's estimated from recent activity in `~/.claude/projects/*.jsonl`), `pct` (% of the 5-hour limit used; needs `rate_limits`, sent to Pro/Max/Ultra subscribers after the first response), `pie` (adds a pie icon that fills as usage grows, before the %) |
| `CLAUDE_STATUSLINE_WEEKLY` | `0` (disabled) | 7-day usage window, shown after the 5-hour one as `󰃭 3d 41%`. The countdown shows only its largest unit, rounded down: days while at least a day is left, then hours, then minutes (`3d`, `20h`, `45m`, `<1m`). Comma-separated list, `1` for `timer,pct`, or `0`. Options: `timer` (countdown to reset), `pct` (% of the 7-day limit used), `pie` (pie icon before the %). Comes only from `rate_limits.seven_day`, so it's hidden when Claude Code doesn't send it. This is the **overall** weekly limit, shared by all models: model-specific weekly limits, such as Fable's, aren't passed to status line scripts and are only shown in `/usage`. With `ICONS=0` it's prefixed `7d` |
| `CLAUDE_STATUSLINE_USAGE_CACHE` | `0` (disabled) | `1` saves the 5-hour and 7-day usage to `~/.claude/statusline/.usage-cache.json` after each reply, for other tools such as Power Tools' Agent Usage. Doesn't change what is shown. A session's first render only records where it is, so the file appears after the next reply |
| `CLAUDE_STATUSLINE_CACHE` | `timer,hit,recache` | Prompt cache status, e.g. `󰈸 47m 98%` while warm and `󰜗 cold 98% 166.6k` once it has gone cold. Comma-separated list or `0`. Options: `timer` (minutes until the cached prefix expires, or `cold`), `hit` (session cache hit ratio), `recache` (when cold, the tokens the next request will re-cache: what idling cost you), `miss` (likely cause of the last cache miss, e.g. `tools_changed`). Green while warm, yellow in the last 5 minutes, red when cold. Counts down while you're idle (pair with `refreshInterval`), and shows `cold` once `expires_at` passes even before Claude Code sends an update. Hidden when caching isn't observed or before the first response. With `ICONS=0` it's prefixed `cache` |
| `CLAUDE_STATUSLINE_REMOTE` | `1` | `1` = show `󰑔 RC` after the model while Remote Control is connected (nothing otherwise); `0` = hide. Claude Code doesn't pass this to status line scripts, so it's read from the session's state file in `~/.claude/sessions/` (`bridgeSessionId`, which is cleared on disconnect); updates within one refresh |
| `CLAUDE_STATUSLINE_CHROME` | `1` | `1` = show `󰊯` after the model while Claude in Chrome is on for the session: started with `--chrome`, or `claudeInChromeDefaultEnabled` was true in `~/.claude/settings.json` when the session started (and no `--no-chrome`). Green while the Chrome extension is connected (a `chrome-native-host` process is running), dimmed when it isn't. `0` = hide. Organization or managed policies that turn Claude in Chrome off aren't detected |
| `CLAUDE_STATUSLINE_PLAN` | `1` | Show `󰈙 plan` after the model when the session has a saved plan (Claude Code saves them as `~/.claude/plans/<name>-of-<session id>.md`). `title` shows the plan's title from its first heading instead (e.g. `󰈙 rpi-upgrade`, up to 30 characters); `0` hides it. Nothing is shown for sessions without a plan |
| `CLAUDE_STATUSLINE_UPDATE_CHECK` | `1` | Check GitHub for a newer release at most once a day, in the background (a refresh never waits on it), and show `󰚰 v2.1.0` when one is available. The check is a single request to `api.github.com` with a `claude-statusline/<version>` user agent. `0` = no network calls |
| `CLAUDE_STATUSLINE_UPDATE_COOLDOWN_DAYS` | `7` | Only announce releases at least this many days old, so a bad release has time to be caught and pulled before you're told about it. Drafts and pre-releases are never announced |
| `CLAUDE_STATUSLINE_FIT` | `1` | `1` = when the line is wider than the terminal, drop lower-priority sections until it fits instead of letting Claude Code cut it off with `…`; `0` = never drop. Uses the `COLUMNS` width Claude Code passes to the script, so it has no effect when you run the script by hand |
| `CLAUDE_STATUSLINE_DROP_ORDER` | `update,daily,cost,plan,cache,context_usage,weekly,effort,dir_short,git,chrome,remote,session,dir` | Order in which sections are dropped to fit. `dir_short` shortens the directory to its last folder; `effort` removes the effort level from the model section. The model and `context_remaining` are never dropped |
| `CLAUDE_STATUSLINE_WIDTH_RESERVE` | `4` | Columns to leave free at the right: Claude Code adds 4 columns of spacing. If you set `padding` in `statusLine`, add twice its value |
| `CLAUDE_STATUSLINE_USAGE_COLOR` | `none` | How rate-limit percentages are colored. `none`: same color as the timer. `pace`: by projected usage at reset (green under 80%, yellow under 100%, orange under 120%, red above), falling back to `amount` during the first 10% of a window. `amount`: green under 50%, yellow under 75%, orange under 90%, red at 90%+ |
| `CLAUDE_STATUSLINE_EFFORT` | `1` | `1` = show the reasoning effort level (`low`, `medium`, `high`, `xhigh`, `max`) next to the model name, colored by level. Hidden when Claude Code doesn't send `effort.level` |
| `CLAUDE_STATUSLINE_DEBUG` | `0` | `1` = show debug info (session timing source, version, model, buffer, raw JSON input) under the status line and write it to the debug log; `log` = write it to the debug log only, keeping the status line clean; `0` = off |
| `CLAUDE_STATUSLINE_DEBUG_LOG` | `~/.claude/claude-statusline/debug.log` | Debug log path. Each run appends an entry with a timestamp, the debug lines, the rendered status line (without colors) and the raw input; the file is trimmed to its last 2000 lines |

### Cache TTLs

| Variable | Default | Description |
|---|---|---|
| `CLAUDE_STATUSLINE_GIT_CACHE_TTL` | `5` | Git data cache lifetime in seconds |
| `CLAUDE_STATUSLINE_DAILY_CACHE_TTL` | `60` | Daily stats cache lifetime in seconds |
| `CLAUDE_STATUSLINE_SESSION_CACHE_TTL` | `30` | Session stats cache lifetime in seconds (transcript fallback only) |

## Autocompact Buffer

The `CONTEXT_REMAINING` section can account for Claude Code's autocompact threshold — the point at which context is automatically compacted, not the absolute end of the context window. This gives you a more accurate picture of how much usable context you have left before a compaction happens.

Compaction happens at the **auto-compact window minus the buffer**. The auto-compact window defaults to the model's full context window, but can be lowered per model with `/autocompact` (or `autoCompactWindow`, `--autocompact`, `CLAUDE_CODE_AUTO_COMPACT_WINDOW`). Claude Code doesn't pass the window to status line scripts directly, so the script derives it from `context_window.used_percentage`, which since Claude Code v2.1.336 is measured against the auto-compact window. While that window is the full context window the result is exact; when it's lower it's an estimate that sharpens as context fills.

Percentages in the `CONTEXT_USAGE` section (`pct_used`, `pct_remaining`) are always against the model's full context window, matching `tokens_fraction`.

### Auto-detection (per model)

The script automatically detects the autocompact buffer **per model** by parsing `/context` output logged in `~/.claude/projects/*.jsonl`. It extracts both the model ID (e.g., `claude-opus-4-6`) and buffer size from each `/context` entry, and stores the results in `~/.claude/claude-statusline/autobuffer-sizes.json`:

```json
{
  "claude-opus-4-6": 33000,
  "claude-opus-4-5-20251101": 45000,
  "claude-haiku-4-5-20251001": 45000
}
```

For auto-detection to work, run `/context` at least once per model in Claude Code. The script scans at most once per hour and caches results persistently — after the first detection, lookups are instant.

If the buffer size for the current model hasn't been detected yet, the statusline will display:

```
Autocompact buffer size not found. Run /context once in Claude Code to auto-detect it, or set CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER.
```

### Manual override

Set `CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER` to skip auto-detection and use a fixed value for all models:

```json
"command": "CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER=33000 ~/claude-statusline/statusline"
```

Set to `0` to disable the buffer adjustment entirely (percentages and token counts will reflect the raw context window, and the "not found" error is suppressed):

```json
"command": "CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER=0 ~/claude-statusline/statusline"
```

The buffer affects the `CONTEXT_REMAINING` section when `CLAUDE_STATUSLINE_CONTEXT_REMAINING_USE_AUTOCOMPACT=1` (the default), and the `tokens_until_autocompact` option of `CONTEXT_USAGE`.

### Debugging

Enable debug mode (`CLAUDE_STATUSLINE_DEBUG=1`) to see the resolved model ID and buffer value:

```
Model ID: claude-opus-4-6 | Autocompact buffer: 33000 tokens
```

## Example Configurations

**Minimal (no icons, context only):**
```json
"command": "CLAUDE_STATUSLINE_ICONS=0 CLAUDE_STATUSLINE_GIT=0 CLAUDE_STATUSLINE_CONTEXT_USAGE=pct_remaining ~/claude-statusline/statusline"
```

**Full monitoring:**
```json
"command": "CLAUDE_STATUSLINE_CONTEXT_USAGE=\"battery_icon,pct_remaining\" CLAUDE_STATUSLINE_COST=\"total_usd,lines_changed\" CLAUDE_STATUSLINE_DAILY=\"messages,sessions\" ~/claude-statusline/statusline"
```

**Developer focus (git + compact context):**
```json
"command": "CLAUDE_STATUSLINE_GIT=\"branch,dirty,add_remove\" CLAUDE_STATUSLINE_CONTEXT_USAGE=battery_icon ~/claude-statusline/statusline"
```

## Testing

Run the visual test matrix to preview all option combinations:

```bash
./statusline-test.sh
```

Or test manually with sample JSON:

```bash
echo '{"model":{"id":"claude-opus-4-6","display_name":"Opus 4.6"},"workspace":{"current_dir":"/tmp/test"},"context_window":{"used_percentage":42,"remaining_percentage":58,"total_input_tokens":85000,"total_output_tokens":12000,"context_window_size":200000},"cost":{"total_cost_usd":0.42,"total_duration_ms":135000,"total_lines_added":156,"total_lines_removed":23}}' | ./statusline
```

## Versioning and Releases

This project follows [Semantic Versioning](https://semver.org/) and [Conventional Commits](https://www.conventionalcommits.org/). Releases are automated with [release-please](https://github.com/googleapis/release-please):

1. Every push to `main` opens or updates a release PR that bumps the version and updates `CHANGELOG.md`, based on the commits since the last release: `fix:` → patch, `feat:` → minor, `!` or a `BREAKING CHANGE:` footer → major.
2. Merging the release PR tags the release and publishes it on GitHub, with these artifacts attached:
   - `claude-statusline-<version>.tar.gz`: the script, test matrix, README and changelog
   - `claude-statusline`: the script on its own
   - `SHA256SUMS`: checksums for both

The version lives in `version.txt` and in `STATUSLINE_VERSION` at the top of `statusline`; release-please updates both.

## Contributing

Commit messages must follow Conventional Commits (`type(scope): summary`, types: `feat`, `fix`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`). A commit-msg hook enforces this locally; enable it once per clone:

```bash
git config core.hooksPath .githooks
```

The hooks also run [ShellCheck](https://www.shellcheck.net/) on staged shell scripts before each commit (install it with `brew install shellcheck`; the hook skips the check if it isn't installed). CI runs the same check on every pull request, with the version pinned in `.github/workflows/lint.yml`. Fix findings rather than silencing them; when a warning is intentional, disable it inline with a comment saying why.
