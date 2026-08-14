#!/bin/bash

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

  shift

  for file in "$@"; do
    body+="${file#"$FOLDER"/}"$'\n'
  done

  notify-send "$title" "${body%$'\n'}"
}

mapfile -d '' -t warning_files < <(find "$FOLDER" -type f -mtime "$WARNING_AGE" -print0)

if ((${#warning_files[@]})); then
  send_notification "Downloads cleanup: files will be deleted in $WARNING_DAYS days" "${warning_files[@]}"
fi

mapfile -d '' -t expired_files < <(find "$FOLDER" -type f -mtime +"$DAYS" -print0)
deleted_files=()

for file in "${expired_files[@]}"; do
  if rm -f -- "$file"; then
    deleted_files+=("$file")
  fi
done

if ((${#deleted_files[@]})); then
  send_notification "Downloads cleanup: files deleted" "${deleted_files[@]}"
fi

# Delete empty folders
find "$FOLDER" -type d -empty -delete
