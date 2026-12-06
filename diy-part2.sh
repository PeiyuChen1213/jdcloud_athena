#!/usr/bin/env bash
set -euo pipefail

# Install iStore, iStoreX, quickstart, and their task dependencies from small8.
# Keep the app in the normal package selection; do not add LuCI apps to the
# device-specific package list, where the image builder may not find them.
./scripts/feeds install -p small8 -f \
  luci-app-store luci-app-istorex luci-app-quickstart quickstart \
  taskd luci-lib-taskd luci-lib-xterm

for package in luci-app-store luci-app-istorex luci-app-quickstart quickstart taskd luci-lib-taskd luci-lib-xterm; do
  test -e "package/feeds/small8/$package" || {
    echo "Feed package was not installed: $package" >&2
    exit 1
  }
done

# Keep the compatibility adjustments used by the reference build when the
# older small-package feed revisions are encountered.
if grep -q '^PKG_VERSION:=0\.1\.27-1$' feeds/small8/luci-app-store/Makefile; then
  sed -i 's/^PKG_VERSION:=0\.1\.27-1$/PKG_VERSION:=0.1.27/; s/^PKG_RELEASE:=$/PKG_RELEASE:=1/' \
    feeds/small8/luci-app-store/Makefile
fi
if grep -q '^PKG_VERSION:=0\.8\.16-1$' feeds/small8/luci-app-quickstart/Makefile; then
  sed -i 's/^PKG_VERSION:=0\.8\.16-1$/PKG_VERSION:=0.8.16/; s/^PKG_RELEASE:=$/PKG_RELEASE:=1/' \
    feeds/small8/luci-app-quickstart/Makefile
fi

clone_package() {
  local url="$1" dest="$2" branch="${3:-}"
  rm -rf "$dest"
  if [[ -n "$branch" ]]; then
    git clone --depth 1 --branch "$branch" "$url" "$dest"
  else
    git clone --depth 1 "$url" "$dest"
  fi
}

# Device image definition in VIKINGYFY/immortalwrt already adds the Athena LED
# app and its Chinese translation for jdcloud_re-cs-02.
grep -q 'define Device/jdcloud_re-cs-02' target/linux/qualcommax/image/ipq60xx.mk
grep -q 'luci-app-athena-led' target/linux/qualcommax/image/ipq60xx.mk

# Set the router identity and management address.
CONFIG_GENERATE=package/base-files/files/bin/config_generate
sed -i 's|lan) ipad=${ipaddr:-"192.168.1.1"} ;;|lan) ipad=${ipaddr:-"192.168.68.1"} ;;|' "$CONFIG_GENERATE"
sed -i "s|set system\\.@system\\[-1\\]\\.hostname='OWRT'|set system.@system[-1].hostname='JDCloud-Athena'|" "$CONFIG_GENERATE"
grep -q '192\.168\.68\.1' "$CONFIG_GENERATE"
grep -q "hostname='JDCloud-Athena'" "$CONFIG_GENERATE"

# Build and select the customized JDCloud Athena Carbon theme.
clone_package https://github.com/PeiyuChen1213/luci-theme-carbon.git package/luci-theme-carbon
clone_package https://github.com/kongfl888/luci-app-adguardhome.git package/luci-app-adguardhome
clone_package https://github.com/destan19/luci-app-harbor-file.git package/luci-app-harbor-file

# Resolve the newest published stable release from the official GitHub Releases API.
OPENCLASH_TAG=$(curl -fsSL https://api.github.com/repos/vernesong/OpenClash/releases/latest | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
[[ "$OPENCLASH_TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
echo "Using official OpenClash stable release: $OPENCLASH_TAG"
clone_package https://github.com/vernesong/OpenClash.git package/luci-app-openclash "$OPENCLASH_TAG"

# Install selected packages from the SSR Plus feed and avoid duplicate OpenClash packages.
./scripts/feeds install -a -f -p small
rm -rf feeds/small/luci-app-openclash package/feeds/small/luci-app-openclash

# Make Carbon the LuCI collection default and remove dashboard from the default app set.
LUCI_COLLECTION=feeds/luci/collections/luci/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-carbon/g; s/luci-theme-argon/luci-theme-carbon/g' "$LUCI_COLLECTION"
sed -i 's/+luci-app-dashboard//g' "$LUCI_COLLECTION"

mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-athena-defaults <<'EOF'
#!/bin/sh
uci -q set luci.main.mediaurlbase='/luci-static/carbon'
uci -q commit luci
uci -q set carbon.home=home
uci -q set carbon.home.enabled='1'
uci -q commit carbon
exit 0
EOF
chmod 755 files/etc/uci-defaults/99-athena-defaults

# Enable zram swap automatically on first boot.
cat > files/etc/uci-defaults/97-zram <<'EOF'
#!/bin/sh
[ -x /etc/init.d/zram ] && /etc/init.d/zram enable
exit 0
EOF
chmod 755 files/etc/uci-defaults/97-zram

# Keep Docker data on the Athena's persistent eMMC storage partition.
cat > files/etc/uci-defaults/98-dockerd <<'EOF'
#!/bin/sh
[ -x /etc/init.d/dockerd ] || exit 0
/etc/init.d/dockerd enable
/etc/init.d/dockerd uciadd
uci -q set dockerd.globals.data_root='/mnt/mmcblk0p27/docker-data'
uci -q commit dockerd
mkdir -p /mnt/mmcblk0p27/docker-data
exit 0
EOF
chmod 755 files/etc/uci-defaults/98-dockerd
