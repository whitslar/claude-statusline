#!/bin/bash
# Claude Code Statusline Script
# Configurable via environment variables

STATUSLINE_VERSION="1.1.0" # x-release-please-version

if [[ "$1" == "--version" || "$1" == "-v" ]]; then
  echo "claude-statusline $STATUSLINE_VERSION"
  exit 0
fi

# Read JSON input from stdin and close stdin to prevent consumption by subprocesses
input=$(cat)
exec 0</dev/null

# =============================================================================
# Configuration (via environment variables with defaults)
# =============================================================================
# CLAUDE_STATUSLINE_DEBUG: 1=show debug info and write it to the debug log, log=write it to
#   the debug log only, 0=off (default: 0)
# CLAUDE_STATUSLINE_DEBUG_LOG: debug log path (default: ~/.claude/statusline-debug.log)
#   Each run appends an entry; the file is trimmed to its last 2000 lines
# CLAUDE_STATUSLINE_COLORS: 1=enabled, 0=disabled (default: 1)
# CLAUDE_STATUSLINE_ICONS: 1=enabled, 0=disabled (default: 1)
# CLAUDE_STATUSLINE_GIT: comma-separated list or 0 to disable
#   Options: branch,ahead_behind,staged,modified,untracked,stash,dirty,hash,add_remove
#   Default: "branch,ahead_behind,staged,modified,add_remove,stash"
# CLAUDE_STATUSLINE_CONTEXT_USAGE: comma-separated list or 0 to disable
#   Options: pct_remaining,pct_used,tokens_fraction,tokens_remaining,tokens_until_autocompact,tokens_used,battery_icon,context_size
#   Default: "battery_icon,pct_remaining"
# CLAUDE_STATUSLINE_COST: comma-separated list or 0 to disable
#   Options: total_usd,duration,lines_added,lines_removed,lines_changed
#   Default: 0 (disabled)
# CLAUDE_STATUSLINE_DAILY: comma-separated list or 0 to disable
#   Options: messages,sessions,tokens,tools
#   Default: 0 (disabled)
# CLAUDE_STATUSLINE_CONTEXT_REMAINING: comma-separated list or 0 to disable
#   Options: battery_icon,pct_remaining,tokens_remaining,tokens_fraction
#   Default: 0 (disabled)
# CLAUDE_STATUSLINE_CONTEXT_REMAINING_USE_AUTOCOMPACT: 1=measure until auto-compact, 0=raw values
#   1 uses the auto-compact window (/autocompact, derived from used_percentage) minus the buffer
#   0 uses the model's full context window
#   Default: 1 (enabled)
# CLAUDE_STATUSLINE_SESSION: 5-hour usage window. Comma-separated list, 1 for the default, or 0 to disable
#   Options: timer,pct,pie
#   pct: % of the 5-hour rate limit used, after the timer (needs rate_limits: Pro/Max/Ultra)
#   pie: put a pie icon that fills with usage before the % (off by default)
#   timer: time until the window resets. Uses rate_limits.five_hour.resets_at when present.
#     Hidden when rate_limits is sent without a five_hour window (no 5-hour limit applies);
#     with no rate_limits at all, estimates from the most recent activity in ~/.claude/projects/*.jsonl
#   Default: "timer,pct" (1 is the same)
# CLAUDE_STATUSLINE_WEEKLY: 7-day usage window. Comma-separated list, 1 for both, or 0 to disable
#   Options: timer,pct,pie (from rate_limits.seven_day; hidden when Claude Code doesn't send it)
#   The countdown shows its largest unit only, rounded down: 3d, 20h, 45m, <1m
#   This is the overall weekly limit; model-specific weekly limits (e.g. Fable's) are only in /usage
#   Default: 0 (disabled)
# CLAUDE_STATUSLINE_CACHE: prompt cache status. Comma-separated list or 0 to disable
#   Options: timer,hit,recache,miss
#   timer: time until the cached prefix goes cold (fire icon), or "cold" (snowflake icon)
#   hit: session cache hit ratio
#   recache: when cold, the tokens the next request will re-cache (what idling cost you)
#   miss: likely cause of the last cache miss (e.g. tools_changed), when there is one
#   Green while warm, yellow in the last 5 minutes, red when cold. Hidden when caching
#   isn't observed or before the first response.
#   Default: "timer,hit,recache"
# CLAUDE_STATUSLINE_REMOTE: 1 to show an indicator while Remote Control is connected, 0 to hide
#   Read from this session's state file in ~/.claude/sessions/ (bridgeSessionId), since
#   Claude Code doesn't pass it to status line scripts. Default: 1
# CLAUDE_STATUSLINE_CHROME: 1 to show an indicator while Claude in Chrome is on for this session, 0 to hide
#   On = session started with --chrome, or claudeInChromeDefaultEnabled in ~/.claude/settings.json
#   (as it was when the session started) without --no-chrome. Bright while the Chrome
#   extension is connected (a chrome-native-host process is running), dim when it isn't.
#   Organization/managed policies that turn Claude in Chrome off aren't detected. Default: 1
# CLAUDE_STATUSLINE_PLAN: show when this session has a saved plan (~/.claude/plans/*-of-<session_id>.md)
#   1 = plan icon and "plan", title = the plan's title from its first heading (up to 30 characters),
#   0 = hide. Default: 1 (nothing is shown when the session has no plan)
# CLAUDE_STATUSLINE_FIT: 1 to drop lower-priority sections when the line is wider than the
#   terminal (COLUMNS, passed by Claude Code), 0 to never drop. Default: 1
# CLAUDE_STATUSLINE_DROP_ORDER: comma-separated order in which sections are dropped to fit
#   Names: daily,cost,plan,cache,context_usage,weekly,effort,dir_short,git,chrome,remote,session,dir
#   (dir_short shortens the directory to its last folder; model and context_remaining are never dropped)
#   Default: "daily,cost,plan,cache,context_usage,weekly,effort,dir_short,git,chrome,remote,session,dir"
# CLAUDE_STATUSLINE_WIDTH_RESERVE: columns to leave free (default: 4, the spacing Claude Code adds;
#   add twice your statusLine padding if you set one)
# CLAUDE_STATUSLINE_USAGE_COLOR: how to color rate-limit usage percentages
#   none: same color as the timer
#   pace: by projected usage at reset (are you on track to hit the limit?)
#   amount: by fixed thresholds on the percentage used
#   Default: none
# CLAUDE_STATUSLINE_EFFORT: 1 to show the reasoning effort level next to the model, 0 to hide
#   Reads effort.level from the JSON input; nothing is shown when it's absent
#   Default: 1 (enabled)
# CLAUDE_STATUSLINE_GIT_CACHE_TTL: cache TTL in seconds (default: 5)
# CLAUDE_STATUSLINE_DAILY_CACHE_TTL: daily stats cache TTL in seconds (default: 60)
# CLAUDE_STATUSLINE_SESSION_CACHE_TTL: session stats cache TTL in seconds (default: 30)
# CLAUDE_STATUSLINE_VERBOSE: 1=show label text (e.g. "left", "until compact", "until reset"), 0=hide
#   Default: 1 (enabled)
# CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER: override auto-detected autocompact buffer (tokens)
#   Default: auto (per-model detection from /context output in ~/.claude/projects/*.jsonl)
#   Detected values are stored per model ID in ~/.claude/autobuffer-sizes.json
#   If not detected for the current model, the statusline shows an error prompting
#   the user to run /context once. Set to 0 to disable buffer adjustment entirely
# CLAUDE_STATUSLINE_DEBUG_TIME: override current time (unix timestamp) for testing

DEBUG_MODE=${CLAUDE_STATUSLINE_DEBUG:-0}
DEBUG_LOG_FILE=${CLAUDE_STATUSLINE_DEBUG_LOG:-"${HOME}/.claude/statusline-debug.log"}
DEBUG_LOG_MAX_LINES=2000
# SHOW_DEBUG_INFO: collect debug info (screen or log); DEBUG_ON_SCREEN: also print it
SHOW_DEBUG_INFO=0
DEBUG_ON_SCREEN=0
case "$DEBUG_MODE" in
  1) SHOW_DEBUG_INFO=1; DEBUG_ON_SCREEN=1 ;;
  log) SHOW_DEBUG_INFO=1 ;;
esac
DEBUG_TIME=${CLAUDE_STATUSLINE_DEBUG_TIME:-}
COLORS_ENABLED=${CLAUDE_STATUSLINE_COLORS:-1}
ICONS_ENABLED=${CLAUDE_STATUSLINE_ICONS:-1}
GIT_OPTIONS=${CLAUDE_STATUSLINE_GIT:-"branch,ahead_behind,staged,modified,add_remove,stash"}
CONTEXT_OPTIONS=${CLAUDE_STATUSLINE_CONTEXT_USAGE:-"tokens_fraction"}
COST_OPTIONS=${CLAUDE_STATUSLINE_COST:-1}
DAILY_OPTIONS=${CLAUDE_STATUSLINE_DAILY:-0}
CONTEXT_REMAINING_OPTIONS=${CLAUDE_STATUSLINE_CONTEXT_REMAINING:-"battery_icon,pct_remaining"}
CONTEXT_REMAINING_USE_AUTOCOMPACT=${CLAUDE_STATUSLINE_CONTEXT_REMAINING_USE_AUTOCOMPACT:-1}
VERBOSE=${CLAUDE_STATUSLINE_VERBOSE:-1}
SESSION_OPTIONS=${CLAUDE_STATUSLINE_SESSION:-"timer,pct"}
[[ "$SESSION_OPTIONS" == "1" ]] && SESSION_OPTIONS="timer,pct"
WEEKLY_OPTIONS=${CLAUDE_STATUSLINE_WEEKLY:-0}
[[ "$WEEKLY_OPTIONS" == "1" ]] && WEEKLY_OPTIONS="timer,pct"
USAGE_COLOR_MODE=${CLAUDE_STATUSLINE_USAGE_COLOR:-none}
CACHE_OPTIONS=${CLAUDE_STATUSLINE_CACHE:-"timer,hit,recache"}
CACHE_WARNING_SECS=300
REMOTE_ENABLED=${CLAUDE_STATUSLINE_REMOTE:-1}
CHROME_ENABLED=${CLAUDE_STATUSLINE_CHROME:-1}
PLAN_OPTIONS=${CLAUDE_STATUSLINE_PLAN:-1}
PLANS_DIR="${HOME}/.claude/plans"
SESSIONS_DIR="${HOME}/.claude/sessions"
FIT_ENABLED=${CLAUDE_STATUSLINE_FIT:-1}
DROP_ORDER=${CLAUDE_STATUSLINE_DROP_ORDER:-"daily,cost,plan,cache,context_usage,weekly,effort,dir_short,git,chrome,remote,session,dir"}
WIDTH_RESERVE=${CLAUDE_STATUSLINE_WIDTH_RESERVE:-4}
EFFORT_OPTIONS=${CLAUDE_STATUSLINE_EFFORT:-1}
GIT_CACHE_TTL=${CLAUDE_STATUSLINE_GIT_CACHE_TTL:-5}
DAILY_CACHE_TTL=${CLAUDE_STATUSLINE_DAILY_CACHE_TTL:-60}
SESSION_CACHE_TTL=${CLAUDE_STATUSLINE_SESSION_CACHE_TTL:-30}
STATS_CACHE_FILE="${HOME}/.claude/stats-cache.json"
PROJECTS_DIR="${HOME}/.claude/projects"
AUTOCOMPACT_BUFFER=${CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER:-auto}

# Session duration in seconds (5 hours, matching Ruby script)
SESSION_DURATION_SECS=$((5 * 3600))
WEEKLY_DURATION_SECS=$((7 * 86400))

# =============================================================================
# Color Definitions (Terminal-themed ANSI codes that respect your color scheme)
# =============================================================================
# Full palette kept for future options; not every color is used yet
# shellcheck disable=SC2034
if [[ "$COLORS_ENABLED" == "1" ]]; then
  # Formatting
  reset=$'\e[0m'
  bold=$'\e[1m'
  dim=$'\e[2m'

  # Basic colors (use terminal's configured colors)
  black=$'\e[30m'
  red=$'\e[31m'
  green=$'\e[32m'
  yellow=$'\e[33m'
  blue=$'\e[34m'
  magenta=$'\e[35m'
  cyan=$'\e[36m'
  white=$'\e[37m'

  # Bright colors (use terminal's bright/bold color variants)
  black_bright=$'\e[90m'
  red_bright=$'\e[91m'
  green_bright=$'\e[92m'
  yellow_bright=$'\e[93m'
  blue_bright=$'\e[94m'
  magenta_bright=$'\e[95m'
  cyan_bright=$'\e[96m'
  white_bright=$'\e[97m'

  # Semantic aliases (map to appropriate colors)
  orange=$'\e[33m'        # yellow (no orange in basic ANSI)
  violet=$'\e[35m'        # magenta
  gray=$'\e[39m'          # bright black (usually gray)
else
  reset=""
  bold=""
  dim=""
  black=""
  red=""
  green=""
  yellow=""
  blue=""
  magenta=""
  cyan=""
  white=""
  black_bright=""
  red_bright=""
  green_bright=""
  yellow_bright=""
  blue_bright=""
  magenta_bright=""
  cyan_bright=""
  white_bright=""
  orange=""
  violet=""
  gray=""
fi

# =============================================================================
# Icon Definitions
# =============================================================================
# Full icon set kept for future options; not every icon is used yet
# shellcheck disable=SC2034
if [[ "$ICONS_ENABLED" == "1" ]]; then
  ICON_ROBOT="  "
  ICON_FOLDER="  "
  ICON_CLOCK=" "
  ICON_TIMER="󰔟 "
  ICON_BRANCH=" "
  ICON_AHEAD="↑"
  ICON_BEHIND="↓"
  ICON_STAGED=" "
  ICON_MODIFIED=" "
  ICON_UNTRACKED="…"
  ICON_STASH=" "
  ICON_DIRTY="●"
  ICON_CLEAN="✔"
  ICON_WINDOW="󱇛 "
  ICON_EFFORT="󰓅 "
  # Pie slices for rate-limit usage: empty, then 1/8 .. 8/8
  ICON_CALENDAR="󰃭 "
  ICON_CACHE_WARM="󰈸 "
  ICON_REMOTE="󰑔 "
  ICON_PLAN="󰈙 "
  ICON_CHROME="󰊯"
  ICON_CACHE_COLD="󰜗 "
  ICON_PIE=("󰝦" "󰪞" "󰪟" "󰪠" "󰪡" "󰪢" "󰪣" "󰪤" "󰪥")
  # Battery icons (Nerd Font)
  ICON_BATTERY_EMPTY="󱃍"
  ICON_BATTERY_10="󰁺"
  ICON_BATTERY_20="󰁻"
  ICON_BATTERY_30="󰁼"
  ICON_BATTERY_40="󰁽"
  ICON_BATTERY_50="󰁾"
  ICON_BATTERY_60="󰁿"
  ICON_BATTERY_70="󰂀"
  ICON_BATTERY_80="󰂁"
  ICON_BATTERY_90="󰂂"
  ICON_BATTERY_FULL="󰁹"
  ICON_BATTERY_CRITICAL="󱟩"
else
  ICON_ROBOT=""
  ICON_FOLDER=""
  ICON_CLOCK=""
  ICON_BRANCH=""
  ICON_AHEAD="^"
  ICON_BEHIND="v"
  ICON_STAGED="S"
  ICON_MODIFIED="M"
  ICON_UNTRACKED="?"
  ICON_STASH="$"
  ICON_DIRTY="*"
  ICON_CLEAN=""
  ICON_WINDOW=""
  ICON_EFFORT=""
  ICON_CALENDAR=""
  ICON_CACHE_WARM="cache "
  ICON_REMOTE=""
  ICON_PLAN=""
  ICON_CHROME="chrome"
  ICON_CACHE_COLD="cache "
  ICON_PIE=()
  ICON_BATTERY_EMPTY="[    ]"
  ICON_BATTERY_10="[=   ]"
  ICON_BATTERY_20="[==  ]"
  ICON_BATTERY_30="[==  ]"
  ICON_BATTERY_40="[=== ]"
  ICON_BATTERY_50="[=== ]"
  ICON_BATTERY_60="[====]"
  ICON_BATTERY_70="[====]"
  ICON_BATTERY_80="[====]"
  ICON_BATTERY_90="[====]"
  ICON_BATTERY_FULL="[====]"
  ICON_BATTERY_CRITICAL="[!!!!]"
fi

# =============================================================================
# Helper Functions - Time, JSON Extraction, Verbose Labels
# =============================================================================
# Returns label text if VERBOSE=1, empty string otherwise
verbose_label() { if [[ "$VERBOSE" == "1" ]]; then echo " $1"; fi; }
# VL is non-empty when VERBOSE=1, so "${VL:+ label}" adds a label without forking a subshell
VL=""; [[ "$VERBOSE" == "1" ]] && VL=1
# Current time, read once per run (or DEBUG_TIME if set for testing)
NOW=${DEBUG_TIME:-$(date +%s)}
get_current_time() { echo "$NOW"; }

# -----------------------------------------------------------------------------
# Parse the JSON input once. Every field the script uses is extracted in a
# single jq call into J_* shell variables (jq startup is ~20 ms, so one call
# per field used to dominate the run time). Values are @sh-quoted for eval.
# -----------------------------------------------------------------------------
J_MODEL_ID="" J_MODEL_NAME="Unknown" J_EFFORT="" J_CURRENT_DIR="" J_PROJECT_DIR="" J_CWD=""
J_VERSION="" J_SESSION_ID="" J_COST=0 J_DURATION=0 J_LINES_ADDED=0 J_LINES_REMOVED=0
J_INPUT_TOKENS=0 J_OUTPUT_TOKENS=0 J_CONTEXT_SIZE=200000 J_CURRENT_TOKENS=0 J_USED_PCT_X100=""
J_HAS_RATE_LIMITS=false J_RL5_PCT="" J_RL5_RESETS="" J_RL7_PCT="" J_RL7_RESETS=""
J_PC_PRESENT=false J_PC_OBSERVED=false J_PC_EXPIRES=null J_PC_HIT=null J_PC_RECACHE=null J_PC_CAUSES=null
J_AUTOBUFFER=""

parse_input() {
  local autobuffer_args=(--argjson ab '[{}]')
  [[ -f "${HOME}/.claude/autobuffer-sizes.json" ]] && \
    autobuffer_args=(--slurpfile ab "${HOME}/.claude/autobuffer-sizes.json")
  echo "$input" | jq -r "${autobuffer_args[@]}" '
    def str: if . == null then "" else tostring end;
    def int_or_empty: if type == "number" then (. + 0.5 | floor | tostring) else "" end;
    (.context_window // {}) as $cw
    | (.rate_limits) as $rl
    | (.prompt_cache) as $pc
    | {
        MODEL_ID: (.model.id | str),
        MODEL_NAME: (.model.display_name // "Unknown" | str),
        EFFORT: (.effort.level | str),
        CURRENT_DIR: (.workspace.current_dir | str),
        PROJECT_DIR: (.workspace.project_dir | str),
        CWD: (.cwd | str),
        VERSION: (.version | str),
        SESSION_ID: (.session_id | str),
        COST: (.cost.total_cost_usd // 0 | str),
        DURATION: (.cost.total_duration_ms // 0 | str),
        LINES_ADDED: (.cost.total_lines_added // 0 | str),
        LINES_REMOVED: (.cost.total_lines_removed // 0 | str),
        INPUT_TOKENS: ($cw.total_input_tokens // 0 | str),
        OUTPUT_TOKENS: ($cw.total_output_tokens // 0 | str),
        CONTEXT_SIZE: ($cw.context_window_size // 200000 | str),
        # Official formula: input + cache creation + cache read; total_input_tokens without current_usage
        CURRENT_TOKENS: (if $cw.current_usage != null
          then ($cw.current_usage | .input_tokens + .cache_creation_input_tokens + .cache_read_input_tokens)
          else ($cw.total_input_tokens // 0) end | str),
        USED_PCT_X100: ($cw.used_percentage | if type == "number" then (. * 100 | int_or_empty) else "" end),
        HAS_RATE_LIMITS: ($rl != null | str),
        RL5_PCT: ($rl.five_hour.used_percentage | int_or_empty),
        RL5_RESETS: ($rl.five_hour.resets_at | if type == "number" then (floor | tostring) else "" end),
        RL7_PCT: ($rl.seven_day.used_percentage | int_or_empty),
        RL7_RESETS: ($rl.seven_day.resets_at | if type == "number" then (floor | tostring) else "" end),
        PC_PRESENT: ($pc != null | str),
        PC_OBSERVED: ($pc.caching_observed // false | str),
        PC_EXPIRES: ($pc.expires_at // "null" | str),
        PC_HIT: (if $pc.hit_ratio == null then "null" else ($pc.hit_ratio * 100 + 0.5 | floor | tostring) end),
        PC_RECACHE: ($pc.recache_tokens_if_cold // "null" | str),
        PC_CAUSES: (($pc.last_miss_cause.causes // []) | if length == 0 then "null" else join(",") end),
        AUTOBUFFER: ($ab[0][.model.id // ""] // "" | str)
      }
    | to_entries[] | "J_\(.key)=\(.value | @sh)"' 2>/dev/null
}
eval "$(parse_input)"

get_debug_info() { if [[ "$SHOW_DEBUG_INFO" == "1" ]]; then echo "$input"; fi; }
get_model_id() { echo "$J_MODEL_ID"; }
get_model_name() { echo "$J_MODEL_NAME"; }
get_effort_level() { echo "$J_EFFORT"; }
get_current_dir() { echo "$J_CURRENT_DIR"; }
get_project_dir() { echo "$J_PROJECT_DIR"; }
get_cwd() { echo "$J_CWD"; }
get_version() { echo "$J_VERSION"; }
get_cost() { echo "$J_COST"; }
get_duration() { echo "$J_DURATION"; }
get_lines_added() { echo "$J_LINES_ADDED"; }
get_lines_removed() { echo "$J_LINES_REMOVED"; }
get_input_tokens() { echo "$J_INPUT_TOKENS"; }
get_output_tokens() { echo "$J_OUTPUT_TOKENS"; }
get_context_window_size() { echo "$J_CONTEXT_SIZE"; }

# Get current context usage using official formula from docs:
# input_tokens + cache_creation_input_tokens + cache_read_input_tokens
# (computed in parse_input; falls back to total_input_tokens without current_usage)
get_current_usage_tokens() { echo "$J_CURRENT_TOKENS"; }

# Percentage of the model's full context window, rounded (ignores autocompact).
# Claude Code's used_percentage is relative to the auto-compact window since
# v2.1.336, so compute full-window percentages from token counts instead.
pct_of() {
  local part="$1" whole="$2"
  [[ $whole -le 0 ]] && { echo 0; return; }
  echo $(( (part * 100 + whole / 2) / whole ))
}

# Resolve the auto-compact window (set via /autocompact, autoCompactWindow,
# --autocompact or CLAUDE_CODE_AUTO_COMPACT_WINDOW). It isn't in the JSON input
# directly, but since v2.1.336 used_percentage = total_input_tokens / window, so
# it can be derived. If the full context window is consistent with
# used_percentage (within rounding), use it exactly; otherwise estimate.
get_autocompact_window() {
  local context_size="$1" tokens="$2"
  local p100="$J_USED_PCT_X100"   # used_percentage x 100, as an integer

  if [[ -z "$p100" || $tokens -le 0 || $context_size -le 0 || $p100 -le 0 ]]; then
    echo "$context_size"
    return
  fi

  # Fixed-point (x100) so it stays in shell arithmetic
  local full100=$((tokens * 10000 / context_size))
  local diff=$((full100 - p100))
  # Consistent with the full window (allow for integer rounding of used_percentage)
  if [[ $diff -gt -100 && $diff -lt 100 ]]; then
    echo "$context_size"
    return
  fi
  local w=$((tokens * 10000 / p100))
  [[ $w -gt $context_size ]] && w=$context_size
  echo "$w"
}

get_curr_dir() {
  local dir
  dir=$J_CURRENT_DIR
  # Abbreviate home directory to ~
  if [[ "$dir" == "${HOME}"* ]]; then
    echo "~${dir#"${HOME}"}"
  else
    echo "$dir"
  fi
}

# =============================================================================
# Git Caching
# =============================================================================
CACHE_DIR="${TMPDIR:-/tmp}/claude-statusline-cache"
mkdir -p "$CACHE_DIR" 2>/dev/null

# is_cache_valid <file> <ttl seconds>
is_cache_valid() {
  local cache_file="$1" ttl="$2"
  if [[ ! -f "$cache_file" ]]; then
    return 1
  fi
  local cache_time file_age
  cache_time=$(stat -f %m "$cache_file" 2>/dev/null || stat -c %Y "$cache_file" 2>/dev/null)
  local now
  now=$NOW
  file_age=$((now - cache_time))
  [[ $file_age -lt $ttl ]]
}

# =============================================================================
# Autocompact Buffer Auto-Detection (per-model, stored in ~/.claude/autobuffer-sizes.json)
# =============================================================================
AUTOBUFFER_FILE="${HOME}/.claude/autobuffer-sizes.json"
AUTOBUFFER_SCAN_MARKER="$CACHE_DIR/autocompact-last-scan"

# Scan all jsonl files for /context output, extract model ID + autocompact buffer pairs,
# and merge into ~/.claude/autobuffer-sizes.json
scan_and_update_autobuffers() {
  if [[ ! -d "$PROJECTS_DIR" ]]; then
    return
  fi

  # Extract "model_id buffer_k" pairs from /context output in all jsonl files
  # Each /context message contains both "claude-model-id · Nk/Nk tokens" and "Autocompact buffer: Nk"
  # awk deduplicates keeping the last value per model and converts Nk → N*1000
  local deduped
  deduped=$(grep -rh "Autocompact buffer:" "$PROJECTS_DIR" 2>/dev/null | \
    while IFS= read -r line; do
      local m b
      m=$(echo "$line" | grep -oE 'claude-[a-z]+-[0-9]+-[0-9]+(-[0-9]+)?' | head -1)
      b=$(echo "$line" | grep -oE 'Autocompact buffer: [0-9]+\.?[0-9]*k' | tail -1 | grep -oE '[0-9]+\.?[0-9]*')
      [[ -n "$m" && -n "$b" ]] && echo "$m $b"
    done | awk '{seen[$1]=$2} END {for (k in seen) printf "%s %d\n", k, seen[k]*1000}')

  if [[ -z "$deduped" ]]; then
    return
  fi

  # Build JSON from deduped pairs in a single jq call
  local new_json
  new_json=$(echo "$deduped" | jq -Rn '[inputs | split(" ") | {(.[0]): (.[1] | tonumber)}] | add // {}')

  # Merge with existing file (new values override old)
  if [[ -f "$AUTOBUFFER_FILE" ]]; then
    local existing
    existing=$(jq '.' "$AUTOBUFFER_FILE" 2>/dev/null || echo "{}")
    jq -n --argjson existing "$existing" --argjson new "$new_json" '$existing + $new' > "$AUTOBUFFER_FILE"
  else
    echo "$new_json" > "$AUTOBUFFER_FILE"
  fi
}

detect_autocompact_buffer() {
  local model_id="$1"

  # Check persistent cache for current model (already looked up by parse_input)
  if [[ -n "$model_id" && -n "$J_AUTOBUFFER" ]]; then
    echo "$J_AUTOBUFFER"
    return
  fi

  # Scan jsonl files and update autobuffer-sizes.json
  # Rate-limit to once per hour, BUT always scan if the current model is missing
  local should_scan=1
  if [[ -f "$AUTOBUFFER_SCAN_MARKER" ]]; then
    local cache_time now file_age
    cache_time=$(stat -f %m "$AUTOBUFFER_SCAN_MARKER" 2>/dev/null || stat -c %Y "$AUTOBUFFER_SCAN_MARKER" 2>/dev/null)
    now=$NOW
    file_age=$((now - cache_time))
    [[ $file_age -lt 3600 ]] && should_scan=0
  fi

  if [[ $should_scan -eq 1 ]]; then
    scan_and_update_autobuffers
    touch "$AUTOBUFFER_SCAN_MARKER"
  fi

  # Try again from updated cache
  if [[ -n "$model_id" && -f "$AUTOBUFFER_FILE" ]]; then
    local result
    result=$(jq -r --arg model "$model_id" '.[$model] // empty' "$AUTOBUFFER_FILE" 2>/dev/null)
    if [[ -n "$result" ]]; then
      echo "$result"
      return
    fi
  fi

  # Model still not found — force one more scan if we skipped earlier
  if [[ $should_scan -eq 0 ]]; then
    scan_and_update_autobuffers
    touch "$AUTOBUFFER_SCAN_MARKER"
    if [[ -n "$model_id" && -f "$AUTOBUFFER_FILE" ]]; then
      local retry
      retry=$(jq -r --arg model "$model_id" '.[$model] // empty' "$AUTOBUFFER_FILE" 2>/dev/null)
      if [[ -n "$retry" ]]; then
        echo "$retry"
        return
      fi
    fi
  fi

  echo ""  # Not found
}

# Resolve autocompact buffer: explicit env var wins, otherwise auto-detect per model
MODEL_ID=$J_MODEL_ID
AUTOCOMPACT_NOT_FOUND=0
if [[ "$AUTOCOMPACT_BUFFER" == "auto" ]]; then
  AUTOCOMPACT_BUFFER=$(detect_autocompact_buffer "$MODEL_ID")
  if [[ -z "$AUTOCOMPACT_BUFFER" ]]; then
    AUTOCOMPACT_NOT_FOUND=1
    AUTOCOMPACT_BUFFER=0
  fi
fi

# =============================================================================
# Git Information Functions
# =============================================================================
# Git data in as few git calls as possible: rev-parse (repo check, root, git
# dir) and one `git status --porcelain=v2 --branch` give branch, ahead/behind,
# staged, modified, untracked and dirty; the stash count is read from the stash
# reflog. add_remove (two `git diff --numstat` calls) and hash run only when
# those options are on. Results are cached per repo and option set.

# Prints key:value lines (branch, ahead_behind, staged, modified, untracked,
# stash, hash, add_remove, dirty), or nothing outside a git repository
collect_git_info() {
  local info repo_root git_dir
  info=$(git rev-parse --show-toplevel --git-common-dir 2>/dev/null) || return
  repo_root="${info%%$'\n'*}"
  git_dir="${info#*$'\n'}"
  [[ "$git_dir" != /* ]] && git_dir="$PWD/$git_dir"

  # Cache key: repo path and option set, as a file name (no md5 subprocess)
  local key="${repo_root}|${GIT_OPTIONS}"
  local cache_file="$CACHE_DIR/git-${key//[^a-zA-Z0-9._-]/_}"
  if is_cache_valid "$cache_file" "$GIT_CACHE_TTL"; then
    cat "$cache_file"
    return
  fi

  local opts=",$GIT_OPTIONS," untracked_mode="-uno"
  [[ "$opts" == *",dirty,"* ]] && untracked_mode="-unormal"
  [[ "$opts" == *",untracked,"* ]] && untracked_mode="-uall"

  local branch="" ahead=0 behind=0 has_upstream=0
  local staged=0 modified=0 untracked=0 dirty=0 line xy
  while IFS= read -r line; do
    case "$line" in
      "# branch.head "*)
        branch="${line#\# branch.head }"
        [[ "$branch" == "(detached)" ]] && branch=""   # as `git branch --show-current`
        ;;
      "# branch.ab "*)
        has_upstream=1
        line="${line#\# branch.ab +}"
        ahead="${line%% *}"
        behind="${line##*-}"
        ;;
      "1 "*|"2 "*)
        dirty=1
        xy="${line:2:2}"
        [[ "${xy:0:1}" != "." ]] && staged=$((staged + 1))
        [[ "${xy:1:1}" != "." ]] && modified=$((modified + 1))
        ;;
      "u "*) dirty=1; staged=$((staged + 1)); modified=$((modified + 1)) ;;
      "? "*) dirty=1; untracked=$((untracked + 1)) ;;
    esac
  done <<< "$(git status --porcelain=v2 --branch "$untracked_mode" 2>/dev/null)"

  local ahead_behind=""
  if [[ $has_upstream -eq 1 ]]; then
    [[ $ahead -gt 0 ]] && ahead_behind+="${ICON_AHEAD}${ahead}"
    [[ $behind -gt 0 ]] && ahead_behind+="${ICON_BEHIND}${behind}"
  fi

  # Stash count: one reflog line per stash entry
  local stash=0
  if [[ -f "$git_dir/logs/refs/stash" ]]; then
    while IFS= read -r line; do stash=$((stash + 1)); done < "$git_dir/logs/refs/stash"
  fi

  local hash=""
  [[ "$opts" == *",hash,"* ]] && hash=$(git rev-parse --short HEAD 2>/dev/null)

  local add_remove=""
  if [[ "$opts" == *",add_remove,"* ]]; then
    local added=0 removed=0 add rem
    while IFS=$'\t' read -r add rem _; do
      [[ "$add" =~ ^[0-9]+$ ]] && added=$((added + add))
      [[ "$rem" =~ ^[0-9]+$ ]] && removed=$((removed + rem))
    done <<< "$(git diff --numstat 2>/dev/null; git diff --cached --numstat 2>/dev/null)"
    [[ $added -gt 0 ]] && add_remove+="${green}+${added}"
    [[ $removed -gt 0 ]] && add_remove+=" ${red}-${removed}"
  fi

  local git_data
  git_data="branch:${branch}
ahead_behind:${ahead_behind}
staged:${staged}
modified:${modified}
untracked:${untracked}
stash:${stash}
hash:${hash}
add_remove:${add_remove}
dirty:${dirty}"
  echo "$git_data" > "$cache_file"
  echo "$git_data"
}

format_git_info() {
  if [[ "$GIT_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local git_data
  git_data=$(collect_git_info)
  [[ -z "$git_data" ]] && { echo ""; return; }

  # Parse key:value lines into g_<key> variables (no grep/cut per option)
  local g_branch="" g_ahead_behind="" g_staged=0 g_modified=0 g_untracked=0
  local g_stash=0 g_hash="" g_add_remove="" g_dirty=0 k v
  while IFS=: read -r k v; do
    case "$k" in
      branch) g_branch="$v" ;; ahead_behind) g_ahead_behind="$v" ;;
      staged) g_staged="$v" ;; modified) g_modified="$v" ;; untracked) g_untracked="$v" ;;
      stash) g_stash="$v" ;; hash) g_hash="$v" ;; add_remove) g_add_remove="$v" ;; dirty) g_dirty="$v" ;;
    esac
  done <<< "$git_data"

  local result=""
  local sep=" "

  local -a options
  IFS=',' read -ra options <<< "$GIT_OPTIONS"
  for opt in "${options[@]}"; do
    case "$opt" in
      branch)
        if [[ -n "$g_branch" ]]; then
          result+="${bold}${ICON_BRANCH}${g_branch}${reset}"
        fi
        ;;
      ahead_behind)
        if [[ -n "$g_ahead_behind" ]]; then
          result+="${sep}${yellow}${g_ahead_behind}${reset}"
        fi
        ;;
      staged)
        if [[ "$g_staged" -gt 0 ]]; then
          result+="${sep}${bold}${cyan}${ICON_STAGED}${g_staged}${reset}"
        fi
        ;;
      modified)
        if [[ "$g_modified" -gt 0 ]]; then
          result+="${sep}${bold}${white}${ICON_MODIFIED}${g_modified}${reset}"
        fi
        ;;
      untracked)
        if [[ "$g_untracked" -gt 0 ]]; then
          result+="${sep}${gray}${ICON_UNTRACKED}${g_untracked}${reset}"
        fi
        ;;
      stash)
        if [[ "$g_stash" -gt 0 ]]; then
          result+="${sep}${magenta}${ICON_STASH}${g_stash}${reset}"
        fi
        ;;
      dirty)
        if [[ "$g_dirty" == "1" ]]; then
          result+="${sep}${red}${ICON_DIRTY}${reset}"
        fi
        ;;
      hash)
        if [[ -n "$g_hash" ]]; then
          result+="${sep}${gray}#${g_hash}${reset}"
        fi
        ;;
      add_remove)
        if [[ -n "$g_add_remove" ]]; then
          result+="${bold}${white}(${g_add_remove}${bold}${white})${reset}"
        fi
        ;;
    esac
  done

  echo "$result"
}

# =============================================================================
# Context Window Functions
# =============================================================================
get_battery_icon() {
  local pct_remaining="$1"

  if [[ $pct_remaining -lt 10 ]]; then
    echo "${bold}${red_bright}${ICON_BATTERY_CRITICAL}${reset}"
  elif [[ $pct_remaining -lt 20 ]]; then
    echo "${red}${ICON_BATTERY_10}${reset}"
  elif [[ $pct_remaining -lt 30 ]]; then
    echo "${orange}${ICON_BATTERY_20}${reset}"
  elif [[ $pct_remaining -lt 40 ]]; then
    echo "${orange}${ICON_BATTERY_30}${reset}"
  elif [[ $pct_remaining -lt 50 ]]; then
    echo "${yellow}${ICON_BATTERY_40}${reset}"
  elif [[ $pct_remaining -lt 60 ]]; then
    echo "${yellow}${ICON_BATTERY_50}${reset}"
  elif [[ $pct_remaining -lt 70 ]]; then
    echo "${green}${ICON_BATTERY_60}${reset}"
  elif [[ $pct_remaining -lt 80 ]]; then
    echo "${green}${ICON_BATTERY_70}${reset}"
  elif [[ $pct_remaining -lt 90 ]]; then
    echo "${green}${ICON_BATTERY_80}${reset}"
  elif [[ $pct_remaining -lt 100 ]]; then
    echo "${green}${ICON_BATTERY_90}${reset}"
  else
    echo "${green}${ICON_BATTERY_FULL}${reset}"
  fi
}

# One decimal, truncated (as bc's scale=1 did), in shell arithmetic
format_tokens() {
  local tokens="$1" tenths
  if [[ $tokens -ge 1000000 ]]; then
    tenths=$((tokens / 100000))
    printf "%d.%dM" $((tenths / 10)) $((tenths % 10))
  elif [[ $tokens -ge 1000 ]]; then
    tenths=$((tokens / 100))
    printf "%d.%dk" $((tenths / 10)) $((tenths % 10))
  else
    echo "$tokens"
  fi
}

format_context_usage() {
  if [[ "$CONTEXT_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local pct_remaining pct_used context_size current_tokens tokens_until_autocompact autocompact_window
  context_size=$J_CONTEXT_SIZE

  # Use official formula: input_tokens + cache_creation_input_tokens + cache_read_input_tokens
  current_tokens=$J_CURRENT_TOKENS
  local tokens_remaining=$((context_size - current_tokens))

  # This section reports against the model's full context window
  pct_used=$(pct_of "$current_tokens" "$context_size")
  pct_remaining=$((100 - pct_used))

  # "Context left until auto-compact" = auto-compact window - buffer - current
  autocompact_window=$(get_autocompact_window "$context_size" "$current_tokens")
  tokens_until_autocompact=$((autocompact_window - AUTOCOMPACT_BUFFER - current_tokens))
  [[ $tokens_until_autocompact -lt 0 ]] && tokens_until_autocompact=0

  local result=""
  local sep=" "

  local -a options
  IFS=',' read -ra options <<< "$CONTEXT_OPTIONS"
  for opt in "${options[@]}"; do
    case "$opt" in
      battery_icon)
        result+=$(get_battery_icon "$pct_remaining")
        ;;
      pct_remaining)
        local color="$green"
        if [[ $pct_remaining -lt 20 ]]; then
          color="$red_bright"
        elif [[ $pct_remaining -lt 40 ]]; then
          color="$orange"
        elif [[ $pct_remaining -lt 60 ]]; then
          color="$yellow"
        fi
        result+="${sep}${color}${pct_remaining}%${reset}"
        ;;
      pct_used)
        local color="$green"
        if [[ $pct_used -gt 80 ]]; then
          color="$red_bright"
        elif [[ $pct_used -gt 60 ]]; then
          color="$orange"
        elif [[ $pct_used -gt 40 ]]; then
          color="$yellow"
        fi
        result+="${sep}${color}used:${pct_used}%${reset}"
        ;;
      tokens_fraction)
        local used_fmt total_fmt
        used_fmt=$(format_tokens "$current_tokens")
        total_fmt=$(format_tokens "$context_size")
        result+="${sep}${reset}${blue}${ICON_WINDOW}${used_fmt}/${total_fmt}${reset}"
        ;;
      tokens_remaining)
        local remaining_fmt
        remaining_fmt=$(format_tokens "$tokens_remaining")
        result+="${sep}${reset}${blue}${remaining_fmt}${reset}${VL:+ left}"
        ;;
      tokens_used)
        local used_fmt
        used_fmt=$(format_tokens "$current_tokens")
        result+="${sep}${reset}${blue}${used_fmt}${reset}${VL:+ used}"
        ;;
      context_size)
        local size_fmt
        size_fmt=$(format_tokens "$context_size")
        result+="${sep}${reset}(${blue}${size_fmt}${reset})"
        ;;
      tokens_until_autocompact)
        local autocompact_fmt
        autocompact_fmt=$(format_tokens "$tokens_until_autocompact")
        result+="${sep}${reset}${blue}${autocompact_fmt}${reset}${VL:+ until compact}"
        ;;
    esac
  done

  echo "$result"
}

# =============================================================================
# Context Remaining Functions (subset with own autocompact toggle)
# =============================================================================
format_context_remaining() {
  if [[ "$CONTEXT_REMAINING_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local context_size current_tokens tokens_remaining pct_remaining effective_size tokens_remaining_label
  context_size=$J_CONTEXT_SIZE
  current_tokens=$J_CURRENT_TOKENS
  tokens_remaining=$((context_size - current_tokens))
  pct_remaining=$((100 - $(pct_of "$current_tokens" "$context_size")))
  effective_size=$context_size
  tokens_remaining_label="left"

  # Adjust for autocompact if enabled
  # Shrinks the effective window to the compaction point (auto-compact window - buffer)
  # so values reflect "until autocompact" rather than raw remaining
  if [[ "$CONTEXT_REMAINING_USE_AUTOCOMPACT" == "1" && $context_size -gt 0 ]]; then
    local compact_at
    compact_at=$(( $(get_autocompact_window "$context_size" "$current_tokens") - AUTOCOMPACT_BUFFER ))
    if [[ $compact_at -gt 0 && $compact_at -lt $context_size ]]; then
      effective_size=$compact_at
      tokens_remaining=$((effective_size - current_tokens))
      [[ $tokens_remaining -lt 0 ]] && tokens_remaining=0
      pct_remaining=$(( (tokens_remaining * 100 + effective_size / 2) / effective_size ))
      tokens_remaining_label="until compact"
    fi
  fi

  local result=""
  local sep=" "

  local -a options
  IFS=',' read -ra options <<< "$CONTEXT_REMAINING_OPTIONS"
  for opt in "${options[@]}"; do
    case "$opt" in
      battery_icon)
        result+=$(get_battery_icon "$pct_remaining")
        ;;
      pct_remaining)
        local color="$green"
        if [[ $pct_remaining -lt 20 ]]; then
          color="$red_bright"
        elif [[ $pct_remaining -lt 40 ]]; then
          color="$orange"
        elif [[ $pct_remaining -lt 60 ]]; then
          color="$yellow"
        fi
        result+="${sep}${color}${pct_remaining}%${reset}"
        ;;
      tokens_remaining)
        local remaining_fmt
        remaining_fmt=$(format_tokens "$tokens_remaining")
        result+="${sep}${reset}${blue}${remaining_fmt}${reset}${VL:+ $tokens_remaining_label}"
        ;;
      tokens_fraction)
        local used_fmt total_fmt
        used_fmt=$(format_tokens "$current_tokens")
        total_fmt=$(format_tokens "$effective_size")
        result+="${sep}${reset}${blue}${used_fmt}/${total_fmt}${reset}"
        ;;
    esac
  done

  echo "$result"
}

# =============================================================================
# Effort Level (effort.level from the JSON input)
# =============================================================================
format_effort() {
  if [[ "$EFFORT_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local level
  level=$J_EFFORT
  [[ -z "$level" ]] && { echo ""; return; }

  # Color by level: higher effort = warmer color (more tokens, slower)
  local color="$reset"
  case "$level" in
    low)    color="$blue" ;;
    medium) color="$green" ;;
    high)   color="$yellow" ;;
    xhigh)  color="$orange" ;;
    max)    color="$red_bright" ;;
  esac

  echo "${color}${ICON_EFFORT}${level}${reset}${VL:+ effort}"
}

# =============================================================================
# Session Cost Functions
# =============================================================================
format_duration() {
  local ms="$1"
  local seconds=$((ms / 1000))
  local minutes=$((seconds / 60))
  local hours=$((minutes / 60))

  if [[ $hours -gt 0 ]]; then
    printf "%dh%dm" "$hours" "$((minutes % 60))"
  elif [[ $minutes -gt 0 ]]; then
    printf "%dm%ds" "$minutes" "$((seconds % 60))"
  else
    printf "%ds" "$seconds"
  fi
}

format_cost() {
  if [[ "$COST_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local total_usd duration lines_added lines_removed
  total_usd=$J_COST
  duration=$J_DURATION
  lines_added=$J_LINES_ADDED
  lines_removed=$J_LINES_REMOVED

  local result=""
  local sep=" "

  local -a options
  IFS=',' read -ra options <<< "$COST_OPTIONS"
  for opt in "${options[@]}"; do
    case "$opt" in
      total_usd)
        if [[ "$total_usd" != "0" && "$total_usd" != "null" ]]; then
          result+="${sep}${green}\$${total_usd}${reset}"
        fi
        ;;
      duration)
        if [[ "$duration" != "0" && "$duration" != "null" ]]; then
          local dur_fmt
          dur_fmt=$(format_duration "$duration")
          result+="${sep}${reset}${dur_fmt}${reset}"
        fi
        ;;
      lines_added)
        if [[ "$lines_added" != "0" && "$lines_added" != "null" ]]; then
          result+="${sep}${green}+${lines_added}${reset}"
        fi
        ;;
      lines_removed)
        if [[ "$lines_removed" != "0" && "$lines_removed" != "null" ]]; then
          result+="${sep}${red}-${lines_removed}${reset}"
        fi
        ;;
      lines_changed)
        local changed=""
        if [[ "$lines_added" != "0" && "$lines_added" != "null" ]]; then
          changed+="${green}+${lines_added}${reset}"
        fi
        if [[ "$lines_removed" != "0" && "$lines_removed" != "null" ]]; then
          changed+="${red}/-${lines_removed}${reset}"
        fi
        if [[ -n "$changed" ]]; then
          result+="${sep}${changed}"
        fi
        ;;
    esac
  done

  echo "$result"
}

# =============================================================================
# Daily Stats Functions (from ~/.claude/stats-cache.json)
# =============================================================================
DAILY_STATS_CACHE_FILE="$CACHE_DIR/daily-stats"

get_daily_stats() {
  # Check if stats file exists
  if [[ ! -f "$STATS_CACHE_FILE" ]]; then
    echo ""
    return
  fi

  # Check cache
  if is_cache_valid "$DAILY_STATS_CACHE_FILE" "$DAILY_CACHE_TTL"; then
    cat "$DAILY_STATS_CACHE_FILE"
    return
  fi

  # Get today's date
  local today
  today=$(date +%Y-%m-%d)

  # Extract today's stats
  local daily_data
  daily_data=$(jq -r --arg date "$today" '
    (.dailyActivity[] | select(.date == $date) | "messages:\(.messageCount)\nsessions:\(.sessionCount)\ntools:\(.toolCallCount)") // "",
    (.dailyModelTokens[] | select(.date == $date) | .tokensByModel | to_entries | map("tokens_\(.key):\(.value)") | .[]) // ""
  ' "$STATS_CACHE_FILE" 2>/dev/null)

  # Add total tokens calculation
  local total_tokens
  total_tokens=$(jq -r --arg date "$today" '
    (.dailyModelTokens[] | select(.date == $date) | .tokensByModel | to_entries | map(.value) | add) // 0
  ' "$STATS_CACHE_FILE" 2>/dev/null)
  daily_data+=$'\n'"tokens_total:${total_tokens}"

  # Write cache
  echo "$daily_data" > "$DAILY_STATS_CACHE_FILE"
  echo "$daily_data"
}

get_cached_daily_value() {
  local key="$1"
  local data="$2"
  echo "$data" | grep "^${key}:" | cut -d: -f2- | head -1
}

format_daily_stats() {
  if [[ "$DAILY_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local daily_data
  daily_data=$(get_daily_stats)

  if [[ -z "$daily_data" ]]; then
    echo ""
    return
  fi

  local result=""
  local sep=" "

  local -a options
  IFS=',' read -ra options <<< "$DAILY_OPTIONS"
  for opt in "${options[@]}"; do
    local value
    case "$opt" in
      messages)
        value=$(get_cached_daily_value "messages" "$daily_data")
        if [[ -n "$value" && "$value" != "0" ]]; then
          result+="${sep}${cyan}${value}msg${reset}"
        fi
        ;;
      sessions)
        value=$(get_cached_daily_value "sessions" "$daily_data")
        if [[ -n "$value" && "$value" != "0" ]]; then
          result+="${sep}${blue}${value}sess${reset}"
        fi
        ;;
      tokens)
        value=$(get_cached_daily_value "tokens_total" "$daily_data")
        if [[ -n "$value" && "$value" != "0" ]]; then
          local tokens_fmt
          tokens_fmt=$(format_tokens "$value")
          result+="${sep}${magenta}${tokens_fmt}tok${reset}"
        fi
        ;;
      tools)
        value=$(get_cached_daily_value "tools" "$daily_data")
        if [[ -n "$value" && "$value" != "0" ]]; then
          result+="${sep}${reset}${value}tools${reset}"
        fi
        ;;
    esac
  done

  echo "$result"
}

# =============================================================================
# Session Usage Functions
# Primary: rate_limits.five_hour.resets_at from the JSON input (exact)
# Fallback: ~/.claude/projects/*.jsonl, matching Ruby statusline.rb logic for 5-hour blocks
# =============================================================================
SESSION_STATS_CACHE_FILE="$CACHE_DIR/session-stats"

# Parse ISO timestamp (UTC) to epoch seconds
parse_timestamp() {
  local ts="$1"
  # Handle ISO 8601 format: 2026-01-27T20:48:00.000Z
  # Timestamps are UTC so we need TZ=UTC for correct parsing
  if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS date command - parse as UTC
    TZ=UTC date -j -f "%Y-%m-%dT%H:%M:%S" "${ts%%.*}" "+%s" 2>/dev/null
  else
    # GNU date handles Z suffix correctly
    date -d "$ts" "+%s" 2>/dev/null
  fi
}

# Round timestamp to start of hour
round_to_hour() {
  local ts="$1"
  echo $(( (ts / 3600) * 3600 ))
}

# Calculate session reset time from most recent activity
# Optimized: only parses the most recent timestamp (not all timestamps)
calculate_session_usage() {
  # Debug output helper
  local session_debug=""
  debug_session() {
    if [[ "$SHOW_DEBUG_INFO" == "1" ]]; then
      session_debug+="$1"$'\n'
    fi
  }

  if [[ ! -d "$PROJECTS_DIR" ]]; then
    echo "reset_secs:$SESSION_DURATION_SECS"$'\n'"debug:"
    return
  fi

  # Skip cache when debugging
  if [[ "$SHOW_DEBUG_INFO" != "1" && -f "$SESSION_STATS_CACHE_FILE" ]]; then
    local cache_time now file_age
    cache_time=$(stat -f %m "$SESSION_STATS_CACHE_FILE" 2>/dev/null || stat -c %Y "$SESSION_STATS_CACHE_FILE" 2>/dev/null)
    now=$NOW
    file_age=$((now - cache_time))
    if [[ $file_age -lt $SESSION_CACHE_TTL ]]; then
      cat "$SESSION_STATS_CACHE_FILE"
      return
    fi
  fi

  local now
  now=$NOW
  debug_session "now_utc: $(date -u -r "$now" "+%Y-%m-%dT%H:%M:%S" 2>/dev/null || date -u -d "@$now" "+%Y-%m-%dT%H:%M:%S" 2>/dev/null)"

  # Find the most recently modified .jsonl file
  local recent_file
  recent_file=$(find "$PROJECTS_DIR" -name "*.jsonl" -type f -print0 2>/dev/null | \
    xargs -0 stat -f '%m %N' 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
  # Fallback for GNU stat
  if [[ -z "$recent_file" ]]; then
    recent_file=$(find "$PROJECTS_DIR" -name "*.jsonl" -type f -printf '%T@ %p\n' 2>/dev/null | \
      sort -rn | head -1 | cut -d' ' -f2-)
  fi
  debug_session "recent_file: ${recent_file##*/}"

  if [[ -z "$recent_file" || ! -f "$recent_file" ]]; then
    echo "reset_secs:$SESSION_DURATION_SECS"$'\n'"debug:$session_debug"
    return
  fi

  # Get just the most recent timestamp (last line with timestamp, much faster than parsing all)
  local last_ts_str
  last_ts_str=$(grep -ohE '"timestamp":"[^"]*"' "$recent_file" 2>/dev/null | \
    tail -1 | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}')
  debug_session "last_timestamp: $last_ts_str"

  if [[ -z "$last_ts_str" ]]; then
    debug_session "no_timestamps_found"
    echo "reset_secs:$SESSION_DURATION_SECS"$'\n'"debug:$session_debug"
    return
  fi

  # Parse the most recent timestamp to get session timing
  local last_ts
  last_ts=$(parse_timestamp "$last_ts_str")
  if [[ -z "$last_ts" ]]; then
    debug_session "parse_failed"
    echo "reset_secs:$SESSION_DURATION_SECS"$'\n'"debug:$session_debug"
    return
  fi

  # Session starts at the hour of the most recent activity
  local session_start session_end
  session_start=$(round_to_hour "$last_ts")
  session_end=$((session_start + SESSION_DURATION_SECS))

  debug_session "last_activity: $last_ts"
  debug_session "session_start: $session_start"
  debug_session "session_end: $session_end"

  # Calculate time until reset
  local reset_secs=$((session_end - now))

  # If session has expired, show full duration
  [[ $reset_secs -lt 0 ]] && reset_secs=$SESSION_DURATION_SECS
  [[ $reset_secs -gt $SESSION_DURATION_SECS ]] && reset_secs=$SESSION_DURATION_SECS

  # Convert debug newlines to pipe separators for single-line output
  local debug_oneline="${session_debug//$'\n'/ | }"
  local result="reset_secs:${reset_secs}"$'\n'"debug:${debug_oneline}"
  if [[ "$SHOW_DEBUG_INFO" != "1" ]]; then
    echo "$result" > "$SESSION_STATS_CACHE_FILE"
  fi
  echo "$result"
}

get_session_value() {
  local key="$1"
  local data="$2"
  echo "$data" | grep "^${key}:" | head -1 | cut -d: -f2-
}

# Temp file for session debug output (subshell workaround)
SESSION_DEBUG_FILE="$CACHE_DIR/session-debug"

# Rate-limit usage helpers (shared by the 5-hour and 7-day windows)

# Pie icon for a usage percentage (empty below 1%, then eighths). Empty with ICONS=0.
usage_pie_icon() {
  local pct="$1"
  [[ ${#ICON_PIE[@]} -eq 0 ]] && return
  local idx=$(( (pct * 8 + 99) / 100 ))   # ceil(pct / 12.5)
  [[ $idx -gt 8 ]] && idx=8
  [[ $idx -lt 0 ]] && idx=0
  echo "${ICON_PIE[$idx]} "
}

# Color for a usage percentage.
# pace: project usage at reset from how much of the window has elapsed. On track
#   to stay under the limit is green; on track to hit it is orange/red. Early in
#   a window the projection is noisy, so it falls back to amount until 10% has elapsed.
# amount: fixed thresholds on the percentage used.
usage_color() {
  local pct="$1" reset_secs="$2" window_secs="$3"
  [[ $pct -ge 100 ]] && { echo "$red_bright"; return; }

  if [[ "$USAGE_COLOR_MODE" == "pace" && -n "$reset_secs" ]]; then
    local elapsed=$((window_secs - reset_secs))
    if [[ $elapsed -ge $((window_secs / 10)) ]]; then
      local projected=$((pct * window_secs / elapsed))
      if   [[ $projected -lt 80 ]];  then echo "$green"
      elif [[ $projected -lt 100 ]]; then echo "$yellow"
      elif [[ $projected -lt 120 ]]; then echo "$orange"
      else echo "$red_bright"; fi
      return
    fi
  fi

  if   [[ $pct -lt 50 ]]; then echo "$green"
  elif [[ $pct -lt 75 ]]; then echo "$yellow"
  elif [[ $pct -lt 90 ]]; then echo "$orange"
  else echo "$red_bright"; fi
}

# Countdown: "3d4h" for a day or more, otherwise "1h23m"
format_countdown() {
  local secs="$1"
  local days=$((secs / 86400))
  local hours=$(((secs % 86400) / 3600))
  local mins=$(((secs % 3600) / 60))
  if [[ $days -gt 0 ]]; then
    echo "${days}d${hours}h"
  else
    echo "$((secs / 3600))h${mins}m"
  fi
}

# Compact countdown, largest unit only, rounded down: "3d", "20h", "45m", "<1m"
format_countdown_compact() {
  local secs="$1"
  if [[ $secs -ge 86400 ]]; then
    echo "$((secs / 86400))d"
  elif [[ $secs -ge 3600 ]]; then
    echo "$((secs / 3600))h"
  elif [[ $secs -ge 60 ]]; then
    echo "$((secs / 60))m"
  else
    echo "<1m"
  fi
}

# Read a rate-limit window ("five_hour" or "seven_day") from the JSON input.
# Prints "<pct> <reset_secs>" (pct rounded), or nothing when the window is absent or expired.
get_rate_limit_window() {
  local window="$1" now="$2" pct resets
  case "$window" in
    five_hour) pct="$J_RL5_PCT"; resets="$J_RL5_RESETS" ;;
    seven_day) pct="$J_RL7_PCT"; resets="$J_RL7_RESETS" ;;
  esac
  [[ -n "$pct" && -n "$resets" && $resets -gt $now ]] && echo "$pct $((resets - now))"
}

# Render "<icon><countdown> [<pie>]<pct>%" for the options requested
format_rate_limit() {
  local opts="$1" pct="$2" reset_secs="$3" window_secs="$4" timer_icon="$5" timer_color="$6" ascii_prefix="$7"
  local countdown_format="${8:-full}"   # full ("1d20h", "1h23m") or compact ("1d", "20h", "45m")
  local result=""

  if [[ -n "$ascii_prefix" && ${#ICON_PIE[@]} -eq 0 ]]; then
    result+="${ascii_prefix} "
  fi

  if [[ ",$opts," == *",timer,"* && -n "$reset_secs" ]]; then
    local countdown
    if [[ "$countdown_format" == "compact" ]]; then
      countdown=$(format_countdown_compact "$reset_secs")
    else
      countdown=$(format_countdown "$reset_secs")
    fi
    result+="${timer_color}${timer_icon}${countdown}${reset}${VL:+ until reset} "
  fi

  if [[ ",$opts," == *",pct,"* && -n "$pct" ]]; then
    # Same color as the timer unless USAGE_COLOR picks a scheme; pie icon only with the pie option
    local color="$timer_color" pie=""
    [[ "$USAGE_COLOR_MODE" == "pace" || "$USAGE_COLOR_MODE" == "amount" ]] && \
      color=$(usage_color "$pct" "$reset_secs" "$window_secs")
    [[ ",$opts," == *",pie,"* ]] && pie=$(usage_pie_icon "$pct")
    result+="${color}${pie}${pct}%${reset}${VL:+ used}"
  fi

  # Trim a trailing space; drop the section if only the prefix is left
  result="${result% }"
  [[ "$result" == "${ascii_prefix}" ]] && result=""
  echo "$result"
}

format_session_usage() {
  if [[ "$SESSION_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  local reset_secs pct session_debug_line now
  now=$NOW

  # Prefer the exact usage and reset time Claude Code provides (Pro/Max/Ultra,
  # after the first API response). If rate_limits is sent without a five_hour
  # window, the account has no 5-hour limit to count down to, so show nothing.
  # Only with no rate_limits at all (e.g. API key users) fall back to estimating
  # the reset time from transcript activity; the percentage has no fallback.
  local window
  window=$(get_rate_limit_window five_hour "$now")
  if [[ -n "$window" ]]; then
    read -r pct reset_secs <<< "$window"
    session_debug_line="source: rate_limits.five_hour | used: ${pct}% | reset_in: ${reset_secs}s"
  elif [[ "$J_HAS_RATE_LIMITS" == "true" ]]; then
    session_debug_line="source: none | rate_limits has no five_hour window, so nothing is shown"
  elif [[ ",$SESSION_OPTIONS," == *",timer,"* ]]; then
    local session_data
    session_data=$(calculate_session_usage)
    reset_secs=$(get_session_value "reset_secs" "$session_data")
    session_debug_line="source: transcripts | $(get_session_value "debug" "$session_data")"
  fi

  # Write debug output to file for parent shell to read
  if [[ "$SHOW_DEBUG_INFO" == "1" ]]; then
    echo "$session_debug_line" > "$SESSION_DEBUG_FILE"
  fi

  format_rate_limit "$SESSION_OPTIONS" "$pct" "$reset_secs" "$SESSION_DURATION_SECS" "$ICON_TIMER" "$yellow" ""
}

format_weekly_usage() {
  if [[ "$WEEKLY_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  # No fallback: the 7-day window only comes from Claude Code's rate_limits
  local window pct reset_secs
  window=$(get_rate_limit_window seven_day "$NOW")
  [[ -z "$window" ]] && { echo ""; return; }
  read -r pct reset_secs <<< "$window"

  # With ICONS=0 there's no calendar icon, so prefix "7d" to tell it apart from the 5-hour window
  format_rate_limit "$WEEKLY_OPTIONS" "$pct" "$reset_secs" "$WEEKLY_DURATION_SECS" "$ICON_CALENDAR" "$yellow" "7d" compact
}

# =============================================================================
# Prompt Cache (prompt_cache from the JSON input)
# =============================================================================
format_prompt_cache() {
  if [[ "$CACHE_OPTIONS" == "0" ]]; then
    echo ""
    return
  fi

  # Fields come from parse_input
  [[ "$J_PC_PRESENT" != "true" ]] && { echo ""; return; }
  local observed="$J_PC_OBSERVED" expires_at="$J_PC_EXPIRES" hit="$J_PC_HIT" recache="$J_PC_RECACHE" causes="$J_PC_CAUSES"
  [[ "$observed" != "true" ]] && { echo ""; return; }

  # Warm only while expires_at is in the future: Claude Code's "warm" flag isn't
  # refreshed while the session is idle, so an expired prefix is treated as cold
  local now remaining=0 cold=1
  now=$NOW
  if [[ "$expires_at" != "null" ]]; then
    remaining=$((expires_at - now))
    [[ $remaining -gt 0 ]] && cold=0
  fi

  local color icon
  if [[ $cold -eq 1 ]]; then
    color="$red_bright"; icon="$ICON_CACHE_COLD"
  elif [[ $remaining -le $CACHE_WARNING_SECS ]]; then
    color="$yellow"; icon="$ICON_CACHE_WARM"
  else
    color="$green"; icon="$ICON_CACHE_WARM"
  fi

  local parts=()
  if [[ ",$CACHE_OPTIONS," == *",timer,"* ]]; then
    if [[ $cold -eq 1 ]]; then
      parts+=("cold")
    elif [[ $remaining -lt 60 ]]; then
      parts+=("<1m${VL:+ until cold}")
    else
      parts+=("$((remaining / 60))m${VL:+ until cold}")
    fi
  fi
  if [[ ",$CACHE_OPTIONS," == *",hit,"* && "$hit" != "null" ]]; then
    parts+=("${hit}%${VL:+ hit}")
  fi
  if [[ ",$CACHE_OPTIONS," == *",recache,"* && $cold -eq 1 && "$recache" != "null" && "$recache" -gt 0 ]]; then
    parts+=("$(format_tokens "$recache")${VL:+ to re-cache}")
  fi
  if [[ ",$CACHE_OPTIONS," == *",miss,"* && "$causes" != "null" ]]; then
    parts+=("${causes//,/+}")
  fi

  [[ ${#parts[@]} -eq 0 ]] && { echo ""; return; }
  local IFS=" "
  echo "${color}${icon}${parts[*]}${reset}"
}

# =============================================================================
# Session state (~/.claude/sessions/<pid>.json), for what Claude Code doesn't
# pass to status line scripts: Remote Control and the session's process
# =============================================================================
# This session's state file, found by session_id, in one jq call:
# prints path, pid and bridgeSessionId separated by \x1f (empty if none)
find_session_state() {
  local session_id="$1"
  [[ -z "$session_id" || ! -d "$SESSIONS_DIR" ]] && return
  jq -r --arg s "$session_id" \
    'select(.sessionId == $s) | [input_filename, (.pid // "" | tostring), (.bridgeSessionId // "")] | join("\u001f")' \
    "$SESSIONS_DIR"/*.json 2>/dev/null | head -1
}

SESSION_ID="$J_SESSION_ID"
SESSION_STATE_FILE="" SESSION_PID="" SESSION_BRIDGE=""
if [[ "$REMOTE_ENABLED" != "0" || "$CHROME_ENABLED" != "0" ]]; then
  IFS=$'\x1f' read -r SESSION_STATE_FILE SESSION_PID SESSION_BRIDGE <<< "$(find_session_state "$SESSION_ID")"
fi

# Remote Control: Claude Code sets bridgeSessionId while connected and resets it
# to null on disconnect (the key is absent if it was never used this session).
format_remote_control() {
  if [[ "$REMOTE_ENABLED" == "0" || -z "$SESSION_STATE_FILE" ]]; then
    echo ""
    return
  fi

  [[ -z "$SESSION_BRIDGE" ]] && { echo ""; return; }

  echo "${magenta}${ICON_REMOTE}RC${reset}${VL:+ remote}"
}

# Claude in Chrome: on when the session was started with --chrome, or when
# claudeInChromeDefaultEnabled was true when it started and --no-chrome wasn't given.
# The default only applies at session start, so the value seen on the session's
# first refresh is cached per session and reused.
CHROME_DEBUG=""
chrome_default_at_start() {
  local cache_file="$CACHE_DIR/chrome-default-${SESSION_ID}"
  if [[ -n "$SESSION_ID" && -f "$cache_file" ]]; then
    cat "$cache_file"
    return
  fi
  local value=false f
  for f in "${HOME}/.claude/settings.json" "${HOME}/.claude/settings.local.json"; do
    [[ -f "$f" ]] || continue
    case "$(jq -r '.claudeInChromeDefaultEnabled | if . == null then "unset" else tostring end' "$f" 2>/dev/null)" in
      true) value=true ;;
      false) value=false ;;
    esac
  done
  [[ -n "$SESSION_ID" ]] && echo "$value" > "$cache_file" 2>/dev/null
  echo "$value"
}

format_chrome() {
  if [[ "$CHROME_ENABLED" == "0" || -z "$SESSION_STATE_FILE" ]]; then
    echo ""
    return
  fi

  local pid="$SESSION_PID" args on=0 reason
  [[ -z "$pid" ]] && { echo ""; return; }
  args=" $(ps -o command= -p "$pid" 2>/dev/null) "

  if [[ "$args" == *" --no-chrome "* ]]; then
    reason="--no-chrome"
  elif [[ "$args" == *" --chrome "* ]]; then
    on=1; reason="--chrome"
  elif [[ "$(chrome_default_at_start)" == "true" ]]; then
    on=1; reason="claudeInChromeDefaultEnabled"
  else
    reason="off by default"
  fi

  # Checking for the extension's host process costs ~25 ms, so only when Chrome is on
  local connected=0
  [[ $on -eq 1 ]] && pgrep -f 'chrome-native-host' >/dev/null 2>&1 && connected=1
  CHROME_DEBUG="$([[ $on -eq 1 ]] && echo on || echo off) ($reason) | extension $([[ $connected -eq 1 ]] && echo connected || echo "not connected")"
  echo "$CHROME_DEBUG" > "$CACHE_DIR/chrome-debug-${SESSION_ID}" 2>/dev/null

  [[ $on -eq 0 ]] && { echo ""; return; }
  # With icons: the Chrome glyph, plus a "chrome" label when verbose. Without: the word itself.
  local label color="$green" status=""
  [[ $connected -eq 0 ]] && { color="$dim"; status=" (not connected)"; }
  if [[ "$ICON_CHROME" == "chrome" ]]; then
    label="chrome$([[ "$VERBOSE" == "1" ]] && echo "$status")"
  else
    label="${ICON_CHROME}${VL:+ chrome${status}}"
  fi
  echo "${color}${label}${reset}"
}

# =============================================================================
# Plan (a saved plan for this session in ~/.claude/plans/)
# =============================================================================
# Claude Code saves plans as <slug>-of-<session_id>.md. Found with a glob and
# read with `read`, so this costs no subprocesses.
PLAN_FILE=""
format_plan() {
  if [[ "$PLAN_OPTIONS" == "0" || -z "$SESSION_ID" || ! -d "$PLANS_DIR" ]]; then
    echo ""
    return
  fi

  local f
  for f in "$PLANS_DIR"/*-of-"$SESSION_ID".md; do
    [[ -f "$f" ]] && { PLAN_FILE="$f"; break; }
  done
  [[ -z "$PLAN_FILE" ]] && { echo ""; return; }

  local label="plan"
  if [[ "$PLAN_OPTIONS" == "title" ]]; then
    local title=""
    IFS= read -r title < "$PLAN_FILE"
    title="${title#"${title%%[!#]*}"}"            # drop leading #s
    title="${title#"${title%%[![:space:]]*}"}"    # and spaces
    title="${title#Plan: }"
    title="${title%% (see *}"                     # drop a trailing "(see ...)" note
    [[ ${#title} -gt 30 ]] && title="${title:0:29}…"
    [[ -n "$title" ]] && label="$title"
  fi

  echo "${blue}${ICON_PLAN}${label}${reset}"
}

# =============================================================================
# Main Output
# =============================================================================

# Timing helper (returns milliseconds since epoch)
get_ms() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    # macOS: use python for millisecond precision
    python3 -c 'import time; print(int(time.time() * 1000))' 2>/dev/null || echo $(($(date +%s) * 1000))
  else
    # Linux: date supports %N for nanoseconds
    echo $(($(date +%s%N) / 1000000))
  fi
}

# Time a calculation and store result
DEBUG_TIMINGS=""
time_calc() {
  local name="$1"
  local start end elapsed
  start=$(get_ms)
  eval "$2"
  end=$(get_ms)
  elapsed=$((end - start))
  if [[ "$SHOW_DEBUG_INFO" == "1" ]]; then
    DEBUG_TIMINGS+="${name}: ${elapsed}ms | "
  fi
}

DEBUG_INFO=$(get_debug_info)

# If autocompact buffer not found and not explicitly disabled, show error and exit
if [[ "$AUTOCOMPACT_NOT_FOUND" == "1" ]]; then
  printf "Autocompact buffer size not found. Run /context once in Claude Code to auto-detect it, or set CLAUDE_STATUSLINE_AUTOCOMPACT_BUFFER.\\n"
  exit 0
fi

# Always run calculations directly (time_calc with eval has issues on macOS)
MODEL=$J_MODEL_NAME
EFFORT_INFO=$(format_effort)
CURRENT_DIR=$(get_curr_dir)
GIT_INFO=$(format_git_info)
CONTEXT_USAGE=$(format_context_usage)
CONTEXT_REMAINING=$(format_context_remaining)
COST_INFO=$(format_cost)
DAILY_STATS=$(format_daily_stats)
SESSION_USAGE=$(format_session_usage)
WEEKLY_USAGE=$(format_weekly_usage)
CACHE_INFO=$(format_prompt_cache)
REMOTE_INFO=$(format_remote_control)
CHROME_INFO=$(format_chrome)
PLAN_INFO=$(format_plan)

# Helper to trim leading/trailing whitespace
trim() {
  local var="$1"
  var="${var#"${var%%[![:space:]]*}"}"  # trim leading
  var="${var%"${var##*[![:space:]]}"}"  # trim trailing
  echo "$var"
}

# Build sections in display order as parallel arrays (bash 3.2 has no
# associative arrays): section_names[i] names section_texts[i]. Empty sections
# are skipped. Names are what CLAUDE_STATUSLINE_DROP_ORDER refers to.
section_names=()
section_texts=()
add_section() {
  local name="$1" text="$2"
  text="${text#"${text%%[![:space:]]*}"}"   # trim leading whitespace
  text="${text%"${text##*[![:space:]]}"}"   # trim trailing whitespace
  [[ -z "$text" ]] && return
  section_names+=("$name")
  section_texts+=("$text")
}

# Alternate renderings used while fitting to the terminal width
DIR_TEXT="${cyan}${ICON_FOLDER}${CURRENT_DIR}${reset}"
DIR_SHORT_TEXT="${cyan}${ICON_FOLDER}${CURRENT_DIR##*/}${reset}"
MODEL_TEXT="${bold}${white}${ICON_ROBOT}${MODEL}${reset}"
MODEL_EFFORT_TEXT="$MODEL_TEXT"
[[ -n "$EFFORT_INFO" ]] && MODEL_EFFORT_TEXT="${MODEL_TEXT} ${EFFORT_INFO}"

add_section dir "$DIR_TEXT"
GIT_INFO_TRIMMED="${GIT_INFO#"${GIT_INFO%%[![:space:]]*}"}"
GIT_INFO_TRIMMED="${GIT_INFO_TRIMMED%"${GIT_INFO_TRIMMED##*[![:space:]]}"}"
[[ -n "$GIT_INFO_TRIMMED" ]] && add_section git "${violet}${GIT_INFO_TRIMMED}${reset}"
add_section model "$MODEL_EFFORT_TEXT"
add_section remote "$REMOTE_INFO"
add_section chrome "$CHROME_INFO"
add_section plan "$PLAN_INFO"
add_section context_remaining "$CONTEXT_REMAINING"
add_section context_usage "$CONTEXT_USAGE"
add_section cost "$COST_INFO"
add_section daily "$DAILY_STATS"
add_section session "$SESSION_USAGE"
add_section weekly "$WEEKLY_USAGE"
add_section cache "$CACHE_INFO"

# Join sections with " | " separator
join_sections() {
  local i out=""
  for i in "${!section_texts[@]}"; do
    if [[ $i -eq 0 ]]; then
      out="${section_texts[$i]}"
    else
      out+=" ${reset}|${reset} ${section_texts[$i]}"
    fi
  done
  echo "$out"
}

# Display width of a rendered line: strip ANSI codes, count characters (not
# bytes). Nerd Font icons and the arrows/bullets used here are one column wide.
visible_width() {
  local text="$1"
  shopt -s extglob
  text="${text//$'\e'\[*([0-9;])m/}"
  local LC_ALL=en_US.UTF-8
  local probe="é"
  [[ ${#probe} -ne 1 ]] && LC_ALL=C.UTF-8
  echo "${#text}"
}

# Remove a section by name, or swap in its shorter rendering
apply_drop_step() {
  local step="$1" i target replacement
  case "$step" in
    dir_short) target=dir; replacement="$DIR_SHORT_TEXT" ;;
    effort)    target=model; replacement="$MODEL_TEXT" ;;
    model|context_remaining) return ;;   # never dropped
    *)         target="$step"; replacement="" ;;
  esac
  local names=() texts=()
  for i in "${!section_names[@]}"; do
    if [[ "${section_names[$i]}" == "$target" ]]; then
      [[ -z "$replacement" ]] && continue
      names+=("$target"); texts+=("$replacement")
    else
      names+=("${section_names[$i]}"); texts+=("${section_texts[$i]}")
    fi
  done
  section_names=("${names[@]}")
  section_texts=("${texts[@]}")
}

output=$(join_sections)

# Fit to the terminal: Claude Code cuts a line that's too wide off with "…",
# so drop sections in DROP_ORDER until it fits (COLUMNS minus the reserve)
FIT_DEBUG=""
if [[ "$FIT_ENABLED" == "1" && "$COLUMNS" =~ ^[0-9]+$ ]]; then
  max_width=$((COLUMNS - WIDTH_RESERVE))
  width=$(visible_width "$output")
  start_width=$width
  dropped=()
  if [[ $width -gt $max_width ]]; then
    IFS=',' read -ra drop_steps <<< "$DROP_ORDER"
    for step in "${drop_steps[@]}"; do
      [[ $width -le $max_width ]] && break
      before="$output"
      apply_drop_step "$step"
      output=$(join_sections)
      [[ "$output" != "$before" ]] && dropped+=("$step")
      width=$(visible_width "$output")
    done
  fi
  FIT_DEBUG="COLUMNS: $COLUMNS | max: $max_width | width: ${start_width} -> ${width} | dropped: ${dropped[*]:-none}"
fi

# Debug info: on screen (DEBUG=1) and in the debug log (DEBUG=1 or DEBUG=log)
if [[ -n "$DEBUG_INFO" ]]; then
  debug_lines=()
  if [[ -f "$SESSION_DEBUG_FILE" ]]; then
    session_debug=$(cat "$SESSION_DEBUG_FILE" 2>/dev/null)
    if [[ -n "$session_debug" ]]; then
      debug_lines+=("Session: ${session_debug}")
    fi
  fi
  debug_lines+=("Version: ${STATUSLINE_VERSION} | Model ID: ${MODEL_ID:-unknown} | Autocompact buffer: ${AUTOCOMPACT_BUFFER} tokens")
  [[ -n "$FIT_DEBUG" ]] && debug_lines+=("Fit: ${FIT_DEBUG}")
  debug_lines+=("Remote Control: $([[ -n "$REMOTE_INFO" ]] && echo connected || echo "not connected")")
  [[ "$CHROME_ENABLED" != "0" && -n "$SESSION_STATE_FILE" && -f "$CACHE_DIR/chrome-debug-${SESSION_ID}" ]] && \
    debug_lines+=("Chrome: $(cat "$CACHE_DIR/chrome-debug-${SESSION_ID}")")

  # Append an entry to the log (status line without ANSI codes, compact input JSON), then trim it
  {
    echo "=== $(date '+%Y-%m-%dT%H:%M:%S%z') ==="
    printf '%s\n' "${debug_lines[@]}"
    echo "Output: $(printf '%s' "$output" | sed $'s/\e\\[[0-9;]*m//g')"
    echo "Input: $(echo "$DEBUG_INFO" | jq -c . 2>/dev/null || echo "$DEBUG_INFO")"
  } >> "$DEBUG_LOG_FILE" 2>/dev/null
  if [[ $(wc -l < "$DEBUG_LOG_FILE" 2>/dev/null || echo 0) -gt $DEBUG_LOG_MAX_LINES ]]; then
    tail -n "$DEBUG_LOG_MAX_LINES" "$DEBUG_LOG_FILE" > "${DEBUG_LOG_FILE}.tmp" 2>/dev/null && \
      mv "${DEBUG_LOG_FILE}.tmp" "$DEBUG_LOG_FILE"
  fi

  if [[ "$DEBUG_ON_SCREEN" == "1" ]]; then
    for line in "${debug_lines[@]}"; do
      output+=$'\n'"${reset}${line}${reset}"
    done
    output+=$'\n'"${reset}Input: ${DEBUG_INFO}${reset}"
  fi
fi

printf "%s\\n" "$output"

# =============================================================================
# Test Commands
# =============================================================================
# Basic test:
# echo '{"model":{"id":"claude-opus-4-6","display_name":"Opus 4.6"},"workspace":{"current_dir":"/Users/demo/projects/myapp"},"context_window":{"used_percentage":42.5,"remaining_percentage":57.5,"total_input_tokens":85000,"total_output_tokens":12000,"context_window_size":200000},"cost":{"total_cost_usd":0.42,"total_duration_ms":135000,"total_lines_added":156,"total_lines_removed":23}}' | ./statusline.sh

# Test with low context:
# echo '{"model":{"id":"claude-opus-4-6","display_name":"Opus 4.6"},"workspace":{"current_dir":"/Users/demo/projects/myapp"},"context_window":{"used_percentage":92,"remaining_percentage":8,"total_input_tokens":180000,"total_output_tokens":4000,"context_window_size":200000}}' | ./statusline.sh

# Test with custom git options:
# CLAUDE_STATUSLINE_GIT="branch,ahead_behind,staged,modified,dirty" ./statusline.sh < test.json

# Test with context + cost:
# CLAUDE_STATUSLINE_CONTEXT_USAGE="battery_icon,pct_remaining,tokens_fraction" CLAUDE_STATUSLINE_COST="total_usd,duration,lines_changed" ./statusline.sh < test.json

# Test with daily stats:
# CLAUDE_STATUSLINE_DAILY="messages,sessions,tokens" ./statusline.sh < test.json

# Test with session usage (5-hour window):
# CLAUDE_STATUSLINE_SESSION="tokens,messages,reset_time" ./statusline.sh < test.json

# Test with different plan:
# CLAUDE_STATUSLINE_SESSION="tokens,messages,reset_time" CLAUDE_STATUSLINE_PLAN="pro" ./statusline.sh < test.json

# Test with everything:
# CLAUDE_STATUSLINE_GIT="branch,ahead_behind,staged,dirty" \
# CLAUDE_STATUSLINE_CONTEXT_USAGE="battery_icon,pct_remaining" \
# CLAUDE_STATUSLINE_COST="total_usd,lines_changed" \
# CLAUDE_STATUSLINE_DAILY="messages,tokens" \
# ./statusline.sh < test.json

# Test with colors disabled:
# CLAUDE_STATUSLINE_COLORS=0 ./statusline.sh < test.json

# Test with icons disabled:
# CLAUDE_STATUSLINE_ICONS=0 ./statusline.sh < test.json

# Test with context remaining (autocompact-adjusted):
# CLAUDE_STATUSLINE_CONTEXT_REMAINING="battery_icon,pct_remaining,tokens_remaining" ./statusline.sh < test.json

# Test with context remaining (raw, no autocompact adjustment):
# CLAUDE_STATUSLINE_CONTEXT_REMAINING="battery_icon,pct_remaining" CLAUDE_STATUSLINE_CONTEXT_REMAINING_USE_AUTOCOMPACT=0 ./statusline.sh < test.json

# Test with git disabled:
# CLAUDE_STATUSLINE_GIT=0 ./statusline.sh < test.json
