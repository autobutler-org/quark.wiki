#!/usr/bin/env bash
# Verify every relative markdown link resolves to a file that exists.
# GitHub wikis render broken links as ordinary text, so nothing complains at
# read time. This catches them at write time instead.
set -uo pipefail

status=0
mapfile -t pages < <(find . -name '*.md' -not -path './.git/*' | sort)

for page in "${pages[@]}"; do
  dir=$(dirname "$page")
  mapfile -t targets < <(
    grep -oE '\]\([^)]+\)' "$page" \
      | sed -E 's/^\]\(//; s/\)$//; s/#.*$//' \
      | grep -E '\.md$' || true
  )
  for target in "${targets[@]}"; do
    [ -n "$target" ] || continue
    case "$target" in http*|mailto:*) continue ;; esac
    if [ ! -f "$dir/$target" ] && [ ! -f "./$target" ]; then
      echo "BROKEN  ${page#./} -> $target"
      status=1
    fi
  done
done

[ "$status" -eq 0 ] && echo "All relative links resolve."
exit "$status"
