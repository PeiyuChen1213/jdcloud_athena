#!/usr/bin/env bash
set -euo pipefail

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

# This target uses per-device rootfs images, so force iStore into Athena's
# DEVICE_PACKAGES as well as the global .config selection.
DEVICE_IMAGE=target/linux/qualcommax/image/ipq60xx.mk
if ! sed -n '/^define Device\/jdcloud_re-cs-02$/,/^endef$/p' "$DEVICE_IMAGE" | grep -qw 'luci-app-store'; then
  sed -i '/^define Device\/jdcloud_re-cs-02$/,/^endef$/ s/^\([[:space:]]*DEVICE_PACKAGES :=.*\)$/\1 luci-app-store/' "$DEVICE_IMAGE"
fi
sed -n '/^define Device\/jdcloud_re-cs-02$/,/^endef$/p' "$DEVICE_IMAGE" | grep -qw 'luci-app-store'

# Set the router identity and management address.
CONFIG_GENERATE=package/base-files/files/bin/config_generate
sed -i 's|lan) ipad=${ipaddr:-"192.168.1.1"} ;;|lan) ipad=${ipaddr:-"192.168.68.1"} ;;|' "$CONFIG_GENERATE"
sed -i "s|set system\\.@system\\[-1\\]\\.hostname='OWRT'|set system.@system[-1].hostname='OpenWrt'|" "$CONFIG_GENERATE"
grep -q '192\.168\.68\.1' "$CONFIG_GENERATE"
grep -q "hostname='OpenWrt'" "$CONFIG_GENERATE"

# Use the upstream Aurora theme, its settings app, and AdGuardHome LuCI app.
clone_package https://github.com/eamonxg/luci-theme-aurora.git package/luci-theme-aurora
clone_package https://github.com/eamonxg/luci-app-aurora-config.git package/luci-app-aurora-config
clone_package https://github.com/kongfl888/luci-app-adguardhome.git package/luci-app-adguardhome
clone_package https://github.com/destan19/luci-app-harbor-file.git package/luci-app-harbor-file

# Resolve the newest published stable release from the official GitHub Releases API.
OPENCLASH_TAG=$(curl -fsSL https://api.github.com/repos/vernesong/OpenClash/releases/latest | python3 -c 'import json, sys; print(json.load(sys.stdin)["tag_name"])')
[[ "$OPENCLASH_TAG" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
echo "Using official OpenClash stable release: $OPENCLASH_TAG"
clone_package https://github.com/vernesong/OpenClash.git package/luci-app-openclash "$OPENCLASH_TAG"

# Install iStore explicitly so it is available to the firmware .config.
# Its runtime dependencies (including taskd and luci-lib-taskd) are resolved
# by the OpenWrt package dependency system.
./scripts/feeds install -a -f -p small
./scripts/feeds install -f -p istore luci-app-store
test -f package/feeds/istore/luci-app-store/Makefile
rm -rf feeds/small/luci-app-openclash package/feeds/small/luci-app-openclash

# Make Aurora the LuCI collection default and remove dashboard from the default app set.
LUCI_COLLECTION=feeds/luci/collections/luci/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-aurora/g; s/luci-theme-argon/luci-theme-aurora/g' "$LUCI_COLLECTION"
sed -i 's/+luci-app-dashboard//g' "$LUCI_COLLECTION"

mkdir -p files/etc/uci-defaults
cat > files/etc/uci-defaults/99-athena-defaults <<'EOF'
#!/bin/sh
uci -q set luci.main.mediaurlbase='/luci-static/aurora'
uci -q commit luci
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
