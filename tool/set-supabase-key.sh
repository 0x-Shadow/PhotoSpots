#!/usr/bin/env bash
# Captures the Supabase key straight from the clipboard and validates it against
# the project before writing env.json — no retyping, no transcription risk.
#
# Usage:
#   1. In the Supabase dashboard, click the copy icon next to the key you want
#      (Publishable key, or Legacy anon key under "View legacy API keys").
#   2. Run:  bash tool/set-supabase-key.sh
set -euo pipefail

PROJECT_URL="https://gurlwhjcqcdntuxgfvlk.supabase.co"
OUT="$(cd "$(dirname "$0")/.." && pwd)/env.json"

clipboard() {
  if command -v wl-paste >/dev/null 2>&1 && [ -n "${WAYLAND_DISPLAY:-}" ]; then
    wl-paste -n
  elif command -v xclip >/dev/null 2>&1; then
    xclip -selection clipboard -o
  elif command -v xsel >/dev/null 2>&1; then
    xsel --clipboard --output
  elif command -v pbpaste >/dev/null 2>&1; then
    pbpaste
  else
    echo "NO_CLIPBOARD_TOOL" >&2
    echo "Install xclip (sudo apt install xclip) or paste manually:" >&2
    echo "  read -r KEY && printf '%s' \"\$KEY\" > \"$OUT\"" >&2
    exit 2
  fi
}

KEY="$(clipboard | tr -d '[:space:]')"

case "$KEY" in
  sb_publishable_*|eyJ*) ;;
  *)
    echo "Clipboard does not look like a Supabase key (got: ${KEY:0,20}...)" >&2
    exit 1 ;;
esac

echo "Key captured: ${KEY:0:18}… (${#KEY} chars)"
printf '{"SUPABASE_URL":"%s","SUPABASE_ANON_KEY":"%s"}\n' "$PROJECT_URL" "$KEY" > "$OUT"
chmod 600 "$OUT"

echo "Validating against the project…"
BODY="$(curl -s -H "apikey: $KEY" -H "Authorization: Bearer $KEY" \
  "$PROJECT_URL/rest/v1/?limit=1")"
if printf '%s' "$BODY" | grep -qi "Invalid API key"; then
  echo "FAILED: the project still rejects this key." >&2
  echo "Check that the project is not paused (Supabase shows a banner)." >&2
  exit 1
fi

echo "OK: key accepted. Response: $(printf '%s' "$BODY" | head -c 160)"
echo "Wrote $OUT"
