#!/usr/bin/env bash
set -euo pipefail

# SSR Plus is maintained in the small feed. OpenClash is pinned separately
# to its official stable release in diy-part2.sh.
if ! grep -qE '^[[:space:]]*src-git[[:space:]]+small[[:space:]]' feeds.conf.default; then
  echo 'src-git small https://github.com/kenzok8/small' >> feeds.conf.default
fi
