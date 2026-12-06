# JDCloud Athena AX6600 firmware

This repository holds the configuration and build workflow for a standalone
custom firmware image for the JDCloud Athena AX6600 (`jdcloud_re-cs-02`). It
builds from the `owrt` branch of [VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt)
and does not store or fork the full upstream source tree.

## Included

- OpenClash, automatically resolved to the newest official stable GitHub release at build time
- SSR Plus from the `kenzok8/small` feed
- iStore and iStoreX from the `kenzok8/small-package` feed, with quickstart and task libraries
- LuCI Wi-Fi schedule for timed wireless on/off
- AdGuardHome LuCI app
- nlbwmon and its LuCI app
- FRPC and its LuCI app
- ksmbd SMB file sharing, disk manager, Harbor File, and ttyd web terminal
- zram kernel module and automatically enabled zram-swap service
- Docker Engine, CLI, Dockerman LuCI interface, and Docker Compose
- Customized JDCloud Athena Carbon theme, selected as the default LuCI theme and homepage
- Athena LED app and Chinese translation from the device definition in the source
- LAN address `192.168.68.1` and hostname `JDCloud-Athena`
- Three distinct JDCloud Wi-Fi names: `JDCloud-2.4G`, `JDCloud-5G-1`, and `JDCloud-5G-2`
- Wi-Fi networks are open by default with no password

The LuCI dashboard app is excluded. The build also uses the Athena device
definition's NSS Wi-Fi support; it does not add the unrelated MediaTek packages
from the reference RAX3000M repository.

The image follows the VIKINGYFY iStore reference's `opkg` package manager
configuration. The build checks the generated firmware manifest for iStore,
iStoreX, scheduled Wi-Fi, and zram before publishing.

Docker stores container data under `/mnt/mmcblk0p27/docker-data` on the Athena's
persistent eMMC partition. The image mounts that partition by its UUID and
enables Docker on first boot. Configure a share path and user in the ksmbd page
before using SMB. Harbor File and ttyd provide broad file and shell access;
keep LuCI and terminal access restricted to the trusted LAN.

## Build

Open **Actions → Build JDCloud Athena AX6600 → Run workflow**. A push to `main`
that changes the firmware configuration, scripts, workflow, or `files/` also
starts a build. Successful builds publish the Athena image as both a workflow
artifact and a GitHub release.

The first boot defaults to `192.168.68.1`. The three Wi-Fi networks have no
password by default.
