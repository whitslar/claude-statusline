#!/bin/bash
# claude-statusline installer
#
#   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/whitslar/claude-statusline/main/install.sh)"
#
# Downloads a release of claude-statusline, verifies it against the release's
# SHA256SUMS, installs it, and (after asking) points Claude Code's statusLine
# setting at it. Nothing is installed if the checksum doesn't match.
#
# Environment variables:
#   CLAUDE_STATUSLINE_VERSION      release tag to install, e.g. v2.0.0 (default: latest)
#   CLAUDE_STATUSLINE_INSTALL_DIR  where to install (default: ~/.local/bin)
#   CLAUDE_STATUSLINE_CONFIGURE    yes = update settings.json without asking,
#                                  no = never touch it (default: ask)
#   CLAUDE_CONFIG_DIR              Claude Code's config directory (default: ~/.claude)
#
# Everything runs inside main(), called on the last line, so a partially
# downloaded script can't run partway.

main() {
  set -euo pipefail

  local repo="whitslar/claude-statusline"
  local version="${CLAUDE_STATUSLINE_VERSION:-latest}"
  local install_dir="${CLAUDE_STATUSLINE_INSTALL_DIR:-$HOME/.local/bin}"
  local configure="${CLAUDE_STATUSLINE_CONFIGURE:-ask}"
  local config_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
  local settings_file="$config_dir/settings.json"
  local asset="claude-statusline"
  local target="$install_dir/$asset"

  # Release download URL (CLAUDE_STATUSLINE_BASE_URL overrides it for testing)
  local base_url
  if [[ -n "${CLAUDE_STATUSLINE_BASE_URL:-}" ]]; then
    base_url="$CLAUDE_STATUSLINE_BASE_URL"
  elif [[ "$version" == "latest" ]]; then
    base_url="https://github.com/$repo/releases/latest/download"
  else
    base_url="https://github.com/$repo/releases/download/$version"
  fi

  say() { printf '%s\n' "$*"; }
  step() { printf '\n==> %s\n' "$*"; }
  die() { printf 'Error: %s\n' "$*" >&2; exit 1; }

  # --- Prerequisites ---------------------------------------------------------
  step "Checking prerequisites"
  command -v curl >/dev/null 2>&1 || die "curl is required"
  command -v jq >/dev/null 2>&1 || die "jq is required (macOS: brew install jq; Debian/Ubuntu: sudo apt install jq)"
  local sha_cmd
  if command -v shasum >/dev/null 2>&1; then
    sha_cmd=(shasum -a 256 -c -)
  elif command -v sha256sum >/dev/null 2>&1; then
    sha_cmd=(sha256sum -c -)
  else
    die "shasum or sha256sum is required to verify the download"
  fi
  say "curl, jq and ${sha_cmd[0]} found"

  # --- Download and verify -----------------------------------------------------
  step "Downloading $asset ($version)"
  local tmp
  tmp=$(mktemp -d)
  # shellcheck disable=SC2064  # expand $tmp now, while it's set
  trap "rm -rf '$tmp'" EXIT

  curl -fsSL -o "$tmp/$asset" "$base_url/$asset" ||
    die "couldn't download $base_url/$asset (does release '$version' exist and include $asset?)"
  curl -fsSL -o "$tmp/SHA256SUMS" "$base_url/SHA256SUMS" ||
    die "couldn't download $base_url/SHA256SUMS"

  step "Verifying checksum"
  local sum_line
  sum_line=$(grep " $asset\$" "$tmp/SHA256SUMS") || die "SHA256SUMS has no entry for $asset"
  (cd "$tmp" && printf '%s\n' "$sum_line" | "${sha_cmd[@]}") ||
    die "checksum mismatch: the download doesn't match SHA256SUMS, so nothing was installed"

  # --- Install -------------------------------------------------------------------
  step "Installing to $target"
  mkdir -p "$install_dir"
  install -m 0755 "$tmp/$asset" "$target"
  say "Installed $("$target" --version)"

  # --- Configure Claude Code ---------------------------------------------------
  step "Configuring Claude Code ($settings_file)"
  local command_path="$target"
  # Written to settings.json as "~/..." (the status line command runs in a shell, which expands it)
  # shellcheck disable=SC2088
  [[ "$command_path" == "$HOME/"* ]] && command_path="~/${command_path#"$HOME/"}"
  local snippet
  snippet=$(jq -n --arg cmd "$command_path" \
    '{statusLine: {type: "command", command: $cmd, refreshInterval: 30}}')

  local current=""
  if [[ -f "$settings_file" ]]; then
    jq -e . "$settings_file" >/dev/null 2>&1 || die "$settings_file isn't valid JSON; fix it, then re-run"
    current=$(jq -r '.statusLine.command // empty' "$settings_file")
  fi

  if [[ "$current" == "$command_path" || "$current" == "$target" ]]; then
    say "statusLine already points at $command_path, nothing to change"
  else
    local answer="n"
    case "$configure" in
      yes) answer="y" ;;
      no) answer="n" ;;
      *)
        if [[ -r /dev/tty ]] && { : < /dev/tty; } 2>/dev/null; then
          [[ -n "$current" ]] && say "Your current statusLine command is: $current"
          printf 'Set statusLine in %s to %s? [y/N] ' "$settings_file" "$command_path"
          read -r answer < /dev/tty || answer="n"
        else
          say "No terminal to ask on, so settings.json was left unchanged"
        fi
        ;;
    esac

    if [[ "$answer" =~ ^[Yy] ]]; then
      mkdir -p "$config_dir"
      if [[ -f "$settings_file" ]]; then
        local backup
        backup="$settings_file.bak-$(date +%Y%m%d-%H%M%S)"
        cp "$settings_file" "$backup"
        say "Backed up your settings to $backup"
        # Keep the other statusLine keys (e.g. padding); set command and refreshInterval
        jq --arg cmd "$command_path" \
          '.statusLine = ((.statusLine // {}) + {type: "command", command: $cmd})
           | .statusLine.refreshInterval = (.statusLine.refreshInterval // 30)' \
          "$settings_file" > "$tmp/settings.json"
      else
        printf '%s\n' "$snippet" > "$tmp/settings.json"
      fi
      jq -e . "$tmp/settings.json" >/dev/null || die "couldn't produce valid settings; $settings_file is unchanged"
      cat "$tmp/settings.json" > "$settings_file"
      say "Updated statusLine in $settings_file"
    else
      say "To use it, add this to $settings_file:"
      say "$snippet"
    fi
  fi

  step "Done"
  say "Restart Claude Code to see the status line."
  say "Options: https://github.com/$repo#configuration"
  say "Update: run this installer again. Uninstall: rm $target and remove statusLine from $settings_file"
}

main "$@"
