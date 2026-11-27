#!/usr/bin/env bash
set -euo pipefail

REMOTE="${RCLONE_REMOTE:-gdrive}"
CONF="${HOME}/.config/rclone/rclone.conf"

has_conf() { [[ -s "$CONF" ]]; }

cmd_setup() {
  if [[ -z "${RCLONE_CONF:-}" ]]; then
    exit 0
  fi
  if ! command -v rclone >/dev/null; then
    curl -fsSL https://rclone.org/install.sh | sudo bash >/dev/null 2>&1
  fi
  mkdir -p "$(dirname "$CONF")"
  printf '%s\n' "$RCLONE_CONF" > "$CONF"
  chmod 600 "$CONF"
}

cmd_fetch() {
  local id="$1" out="$2"
  mkdir -p "$(dirname "$out")"
  if has_conf; then
    local tmpd
    tmpd="$(mktemp -d)"
    rclone backend copyid "${REMOTE}:" "$id" "$tmpd/" >/dev/null 2>&1
    local f
    f="$(find "$tmpd" -type f | head -n1)"
    [[ -n "$f" ]] || exit 1
    mv "$f" "$out"
    rm -rf "$tmpd"
  else
    curl -fsSL -o "$out" "https://drive.usercontent.google.com/download?id=${id}&export=download&confirm=t"
  fi
  local size
  size=$(stat -c %s "$out")
  if [[ "$size" -eq 0 ]] || head -c 200 "$out" | grep -qi '<html'; then
    exit 1
  fi
}

cmd_upload() {
  local file="$1" name="${2:-$(basename "$1")}"
  if ! has_conf; then
    exit 0
  fi
  : "${RESULTS_FOLDER_ID:?}"
  rclone copyto "$file" "${REMOTE}:${name}" --drive-root-folder-id "$RESULTS_FOLDER_ID" \
    --retries 5 --low-level-retries 10 >/dev/null 2>&1
}

case "${1:-}" in
  setup)  cmd_setup ;;
  fetch)  shift; cmd_fetch "$@" ;;
  upload) shift; cmd_upload "$@" ;;
  *) exit 2 ;;
esac
