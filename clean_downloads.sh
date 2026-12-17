#!/bin/bash

# Populate mapfile arrays in this shell and propagate errors from find.
shopt -s lastpipe
set -o pipefail

FOLDER="$HOME/Downloads"
DAYS=30  # Number of days before deletion
WARNING_DAYS=7
WARNING_AGE=$((DAYS - WARNING_DAYS + 1))

XDG_RUNTIME_DIR="/run/user/$(id -u)"
DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
export XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS

send_notification() {
  local title="$1"
  local body=""
  local file
  local LC_ALL=C  # Measure the notification body in bytes.

  shift

  for file in "$@"; do
    body+="${file#"$FOLDER"/}"$'\n'
  done

  # Linux limits the size of a single command-line argument.
  if ((${#body} > 131072)); then
    body="$# files in $FOLDER"
  fi
  notify-send -- "$title" "${body%$'\n'}"
}

failures=()
find "$FOLDER" -type f -mtime "$WARNING_AGE" -print0 | mapfile -d '' -t warning_files ||
  failures+=("Could not finish scanning $FOLDER for upcoming deletions.")

if ((${#warning_files[@]})); then
  send_notification "Downloads cleanup: files will be deleted in $WARNING_DAYS days" "${warning_files[@]}" ||
    failures+=("Could not send the advance warning notification.")
fi

find "$FOLDER" -type f -mtime +"$DAYS" -print0 | mapfile -d '' -t expired_files ||
  failures+=("Could not finish scanning $FOLDER for expired files.")
deleted_files=()

for file in "${expired_files[@]}"; do
  if rm -f -- "$file"; then
    deleted_files+=("$file")
  else
    failures+=("Could not delete ${file#"$FOLDER"/}.")
  fi
done

if ((${#deleted_files[@]})); then
  send_notification "Downloads cleanup: files deleted" "${deleted_files[@]}" ||
    failures+=("Could not send the deletion notification.")
fi

find "$FOLDER" -mindepth 1 -type d -empty -delete ||
  failures+=("Could not finish removing empty folders in $FOLDER.")

if ((${#failures[@]})); then
  details=$(printf '%s\n' "${failures[@]}")
  logger -t clean-downloads -- "Downloads cleanup failed: $details"
  notify-send --urgency=critical "Downloads cleanup failed" "$details"
  exit 1
fi
