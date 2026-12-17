#!/bin/bash

set -euo pipefail

SCRIPT_SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_SCRIPT="$SCRIPT_SOURCE/clean_downloads.sh"
TARGET_SCRIPT="$HOME/.local/bin/clean_downloads.sh"
ANACRON_DIR="$HOME/.local/var/spool/anacron"
ANACRONTAB_DIR="$HOME/.local/etc"
ANACRONTAB_FILE="$ANACRONTAB_DIR/anacrontab"
CRON_LINE='0 * * * * /usr/sbin/anacron -s -t "${HOME}/.local/etc/anacrontab" -S "${HOME}/.local/var/spool/anacron"'
ANACRON_JOB='1       10      clean.downloads "$HOME/.local/bin/clean_downloads.sh"'

if [ ! -f "$SOURCE_SCRIPT" ]; then
  echo "Missing source script: $SOURCE_SCRIPT" >&2
  exit 1
fi

if ! cmp -s "$SOURCE_SCRIPT" "$TARGET_SCRIPT" || [ ! -x "$TARGET_SCRIPT" ]; then
  install -Dm755 "$SOURCE_SCRIPT" "$TARGET_SCRIPT"
  echo "Installed $TARGET_SCRIPT"
fi

mkdir -p "$ANACRON_DIR" "$ANACRONTAB_DIR"

CURRENT_CRONTAB="$(mktemp)"
CRONTAB_ERROR="$(mktemp)"
UPDATED_ANACRONTAB="$(mktemp "$ANACRONTAB_DIR/.anacrontab.XXXXXXXX")"
trap 'rm -f "$CURRENT_CRONTAB" "$CRONTAB_ERROR" "$UPDATED_ANACRONTAB"' EXIT

# Run with the home inherited from user cron, before any job-specific overrides.
printf '%s\n' "$ANACRON_JOB" > "$UPDATED_ANACRONTAB"
if [ -f "$ANACRONTAB_FILE" ]; then
  # Older installations copied the system schedule, which can vary across Ubuntu releases.
  awk '
    $3 == "clean.downloads" && $1 ~ /^[0-9]+$/ { next }
    $0 == "HOME=/root" { system_defaults = 1; next }
    system_defaults && $0 == "LOGNAME=root" { next }
    system_defaults && $3 ~ /^cron[.](daily|weekly|monthly|yearly)$/ &&
      $4 == "run-parts" && $5 == "--report" && $6 == ("/etc/" $3) { next }
    { print }
  ' "$ANACRONTAB_FILE" >> "$UPDATED_ANACRONTAB"
fi
/usr/sbin/anacron -T -t "$UPDATED_ANACRONTAB" -S "$ANACRON_DIR"
if ! cmp -s "$UPDATED_ANACRONTAB" "$ANACRONTAB_FILE"; then
  mv "$UPDATED_ANACRONTAB" "$ANACRONTAB_FILE"
  echo "Updated $ANACRONTAB_FILE"
fi

if ! LC_ALL=C crontab -l > "$CURRENT_CRONTAB" 2> "$CRONTAB_ERROR"; then
  if ! grep -q '^no crontab for ' "$CRONTAB_ERROR"; then
    cat "$CRONTAB_ERROR" >&2
    exit 1
  fi
fi

if ! grep -Fqx "$CRON_LINE" "$CURRENT_CRONTAB"; then
  printf '%s\n' "$CRON_LINE" >> "$CURRENT_CRONTAB"
  crontab "$CURRENT_CRONTAB"
  echo "Updated user crontab"
fi
