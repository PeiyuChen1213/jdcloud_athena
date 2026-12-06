#!/usr/bin/env bash
set -euo pipefail

# SSR Plus is maintained in the small feed. OpenClash is pinned separately
# to its official stable release in diy-part2.sh.
if ! grep -qE '^[[:space:]]*src-git[[:space:]]+small[[:space:]]' feeds.conf.default; then
  echo 'src-git small https://github.com/kenzok8/small' >> feeds.conf.default
fi

# iStore and its task libraries are maintained in the small-package feed.
if ! grep -qE '^[[:space:]]*src-git[[:space:]]+small8[[:space:]]' feeds.conf.default; then
  echo 'src-git small8 https://github.com/kenzok8/small-package' >> feeds.conf.default
fi
