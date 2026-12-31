#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

MODULES=(
  extensions/reality-sni/00-env-utils.sh
  extensions/reality-sni/01-read-existing.sh
  extensions/reality-sni/02-server-config.sh
  extensions/reality-sni/03-client-config.sh
  extensions/reality-sni/04-subscription-output.sh
)

OUT_DIR="${OUT_DIR:-$ROOT_DIR/dist}"
OUTPUT="$OUT_DIR/change-reality-sni.sh"
mkdir -p "$OUT_DIR"

cat > "$OUTPUT" <<'SCRIPTHEADER'
#!/bin/bash
set -euo pipefail
SCRIPTHEADER

for module in "${MODULES[@]}"; do
  cat "$ROOT_DIR/$module" >> "$OUTPUT"
  printf '\n' >> "$OUTPUT"
done
chmod +x "$OUTPUT"

echo "Generated $OUTPUT"
