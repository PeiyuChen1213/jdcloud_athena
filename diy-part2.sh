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

# Linux 6.18 added this optional KVM UBSAN symbol. OpenWrt's generic config
# fragment does not yet mention it, and Kbuild syncconfig prompts interactively
# for unknown symbols when building in CI. Athena does not use KVM UBSAN.
KERNEL_CONFIG=target/linux/generic/config-6.18
sed -i '/^CONFIG_UBSAN_KVM_EL2=/d; /^# CONFIG_UBSAN_KVM_EL2 is not set$/d' "$KERNEL_CONFIG"
printf '\n# CONFIG_UBSAN_KVM_EL2 is not set\n' >> "$KERNEL_CONFIG"
grep -qx '# CONFIG_UBSAN_KVM_EL2 is not set' "$KERNEL_CONFIG"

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

# Install only selected packages. Installing every package in every feed can
# expose unrelated broken Kconfig symbols (for example qt5base/fwknopd) during
# defconfig, even though those packages are never built into this firmware.
./scripts/feeds install -d y \
  luci-app-package-manager luci-app-nlbwmon luci-app-frpc \
  luci-app-ksmbd luci-app-diskman luci-app-ttyd luci-app-dockerman
./scripts/feeds install -d y -p small luci-app-ssr-plus
./scripts/feeds install -d y -p istore luci-app-store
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
