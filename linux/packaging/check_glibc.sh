#!/usr/bin/env bash
set -euo pipefail

BUNDLE_DIR="$1"
MAX="$2"
worst=""
while IFS= read -r -d '' file; do
  if ! file -b "$file" | grep -q '^ELF'; then continue; fi
  need=$(objdump -T "$file" 2>/dev/null | grep -o 'GLIBC_[0-9.]*' | sed 's/GLIBC_//' | sort -uV | tail -1 || true)
  [ -n "$need" ] || continue
  echo "$need $file"
  if [ "$(printf '%s\n%s\n' "$need" "$MAX" | sort -V | tail -1)" != "$MAX" ]; then
    worst="$worst $file ($need)"
  fi
done < <(find "$BUNDLE_DIR" -type f \( -name termphin -o -name '*.so*' \) -print0)
if [ -n "$worst" ]; then
  echo "Needs a glibc newer than $MAX:$worst" >&2
  exit 1
fi
echo "Every binary runs on glibc $MAX"
