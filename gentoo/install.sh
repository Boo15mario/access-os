#!/bin/bash
# Access OS (Gentoo edition) — scripted, unattended install.
#
# Installs Access OS, based on Gentoo, onto a whole disk:
# stage3 -> Access OS profile -> the @access-os stack -> kernel,
# bootloader, user, GDM. No prompts; everything is configured from
# the variables below (override via the environment).
#
# Usage (as root, from a Gentoo install environment or any Linux
# live/installer environment with the standard tools — sfdisk,
# mkfs.ext4, mkfs.vfat, curl, tar):
#
#     ./install.sh /dev/sdX
#
# WARNING: the target disk is wiped.
#
# The test user created below (and the root password, set to the
# same value so the proof VMs are debuggable from the console) is a
# THROWAWAY proof credential. Change both passwords immediately
# after a real install:  passwd accessos  /  passwd
#
# Environment overrides:
#   ACCESS_OS_HOSTNAME   default: access-os
#   ACCESS_OS_USERNAME   default: accessos
#   ACCESS_OS_PASSWORD   default: accessos   (throwaway, see above)
#   ACCESS_OS_TIMEZONE   default: America/Chicago
#   ACCESS_OS_JOBS       default: 4          (MAKEOPTS -j)
#   ACCESS_OS_SERIAL_CONSOLE=1               add console=ttyS0 to
#                                            the kernel command line
#                                            (for VM proof serial logs)

set -uo pipefail

DISK="${1:-}"
HOSTNAME="${ACCESS_OS_HOSTNAME:-access-os}"
USERNAME="${ACCESS_OS_USERNAME:-accessos}"
PASSWORD="${ACCESS_OS_PASSWORD:-accessos}"
TIMEZONE="${ACCESS_OS_TIMEZONE:-America/Chicago}"
JOBS="${ACCESS_OS_JOBS:-4}"
PROFILE="access-os:default/linux/amd64/23.0/desktop/gnome/systemd/access-os"
OVERLAY_TARBALL="https://github.com/Boo15mario/boo15mario-gentoo-overlay/archive/refs/heads/main.tar.gz"
STAGE3_LIST="https://distfiles.gentoo.org/releases/amd64/autobuilds/current-stage3-amd64-desktop-systemd/latest-stage3-amd64-desktop-systemd.txt"
STAGE3_BASE="https://distfiles.gentoo.org/releases/amd64/autobuilds/current-stage3-amd64-desktop-systemd"
PORTAGE_SNAPSHOT="https://distfiles.gentoo.org/snapshots/portage-latest.tar.xz"
BINHOST="https://distfiles.gentoo.org/releases/amd64/binpackages/23.0/x86-64/"
ROOTMNT=/mnt/gentoo
WORKDIR="$(mktemp -d /tmp/access-os-install.XXXXXX)"

log() { echo "[access-os-install] $*"; }
die() { echo "[access-os-install] ERROR: $*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "run as root"
[ -n "$DISK" ] || die "usage: $0 /dev/<disk>"
[ -b "$DISK" ] || die "$DISK is not a block device"
for t in sfdisk mkfs.ext4 mkfs.vfat curl tar blkid mount chroot; do
	command -v "$t" >/dev/null || die "missing tool: $t"
done

# Partition device naming: /dev/sda -> /dev/sda1, /dev/vdb -> /dev/vdb1,
# /dev/nvme0n1 -> /dev/nvme0n1p1, /dev/mmcblk0 -> /dev/mmcblk0p1.
case "$DISK" in
	*[0-9]) PARTP="${DISK}p" ;;
	*)      PARTP="${DISK}" ;;
esac
BIOSBOOT="${PARTP}1"
ESP="${PARTP}2"
ROOTPART="${PARTP}3"

# ---------------------------------------------------------------- phase A
set -e

log "wiping and partitioning $DISK (GPT: bios_boot 2M, ESP 512M, root rest)"
sfdisk --wipe always "$DISK" <<EOF
label: gpt
size=2M,type=21686148-6449-6E6F-744E-656564454649,name="bios_boot"
size=512M,type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B,name="ESP"
type=0FC63DAF-8483-4772-8E79-3D69D8477DE4,name="root"
EOF
# Wait for the partition nodes to appear.
for i in $(seq 1 20); do
	[ -b "$ROOTPART" ] && break
	sleep 1
done
[ -b "$ROOTPART" ] || die "partition devices did not appear"

log "formatting: ESP=$ESP (vfat), root=$ROOTPART (ext4)"
mkfs.vfat -F 32 "$ESP" >/dev/null
mkfs.ext4 -F -L access-os-root "$ROOTPART" >/dev/null

mkdir -p "$ROOTMNT"
mount "$ROOTPART" "$ROOTMNT"
mkdir -p "$ROOTMNT/boot/efi"
mount "$ESP" "$ROOTMNT/boot/efi"

log "fetching stage3 list"
# The latest-stage3-*.txt files are PGP-clearsigned and list the
# tarball by bare filename under current-stage3-*/ (older ones used
# a <timestamp>/ prefix) — grep the tarball path out, either shape.
STAGE3_REL="$(curl -fsSL "$STAGE3_LIST" | grep -oE '([0-9TZ]+/)?stage3-amd64-desktop-systemd-[0-9TZ]+\.tar\.xz' | head -n 1)"
[ -n "$STAGE3_REL" ] || die "could not parse stage3 list"
STAGE3_FILE="$(basename -- "$STAGE3_REL")"
# Big downloads go on the target disk, not the installer's root:
# a stage3 is ~1G and an installer environment may be small.
DLDIR="$ROOTMNT/.install-downloads"
mkdir -p "$DLDIR"
log "downloading $STAGE3_FILE"
curl -fsSL -o "$DLDIR/$STAGE3_FILE" "$STAGE3_BASE/$STAGE3_REL"
curl -fsSL -o "$DLDIR/$STAGE3_FILE.DIGESTS" "$STAGE3_BASE/$STAGE3_REL.DIGESTS"
EXPECTED="$(awk -v f="$STAGE3_FILE" '$2 == f && length($1) == 128 {print $1; exit}' "$DLDIR/$STAGE3_FILE.DIGESTS")"
[ -n "$EXPECTED" ] || die "no SHA512 for $STAGE3_FILE in DIGESTS"
echo "$EXPECTED  $DLDIR/$STAGE3_FILE" | sha512sum -c - >/dev/null \
	|| die "stage3 SHA512 mismatch"
log "stage3 checksum verified"

log "extracting stage3"
tar xpf "$DLDIR/$STAGE3_FILE" -C "$ROOTMNT" \
	--xattrs-include='*.*' --numeric-owner

log "fetching ::gentoo snapshot"
curl -fsSL -o "$DLDIR/portage-latest.tar.xz" "$PORTAGE_SNAPSHOT"
mkdir -p "$ROOTMNT/var/db/repos/gentoo"
tar -xJf "$DLDIR/portage-latest.tar.xz" -C "$ROOTMNT/var/db/repos/gentoo" \
	--strip-components=1

log "registering the access-os overlay"
mkdir -p "$ROOTMNT/var/db/repos/access-os"
curl -fsSL "$OVERLAY_TARBALL" | tar -xz -C "$ROOTMNT/var/db/repos/access-os" \
	--strip-components=1

mkdir -p "$ROOTMNT/etc/portage/repos.conf" "$ROOTMNT/etc/portage/binrepos.conf"
cat > "$ROOTMNT/etc/portage/repos.conf/gentoo.conf" <<'EOF'
[gentoo]
location = /var/db/repos/gentoo
sync-type = rsync
sync-uri = rsync://rsync.gentoo.org/gentoo-portage
auto-sync = yes
EOF
cat > "$ROOTMNT/etc/portage/repos.conf/access-os.conf" <<'EOF'
[access-os]
location = /var/db/repos/access-os
sync-type = git
sync-uri = https://github.com/Boo15mario/boo15mario-gentoo-overlay.git
sync-depth = 1
auto-sync = yes
EOF
cat > "$ROOTMNT/etc/portage/binrepos.conf/gentoo.conf" <<EOF
[gentoo]
priority = 9999
sync-uri = $BINHOST
EOF
cat > "$ROOTMNT/etc/portage/make.conf" <<EOF
# Access OS (Gentoo edition) — written by gentoo/install.sh.
COMMON_FLAGS="-O2 -pipe"
CFLAGS="\${COMMON_FLAGS}"
CXXFLAGS="\${COMMON_FLAGS}"
FCFLAGS="\${COMMON_FLAGS}"
FFLAGS="\${COMMON_FLAGS}"
MAKEOPTS="-j$JOBS"
EMERGE_DEFAULT_OPTS="--jobs=1"
ACCEPT_LICENSE="*"
GRUB_PLATFORMS="efi-64 pc"
EOF

cp /etc/resolv.conf "$ROOTMNT/etc/resolv.conf"

ESP_UUID="$(blkid -s UUID -o value "$ESP")"
ROOT_UUID="$(blkid -s UUID -o value "$ROOTPART")"
cat > "$ROOTMNT/etc/fstab" <<EOF
UUID=$ROOT_UUID / ext4 defaults,noatime 0 1
UUID=$ESP_UUID /boot/efi vfat defaults,noatime 0 2
/swapfile none swap sw 0 0
EOF

log "creating 2G swapfile"
fallocate -l 2G "$ROOTMNT/swapfile" || dd if=/dev/zero of="$ROOTMNT/swapfile" bs=1M count=2048
chmod 600 "$ROOTMNT/swapfile"
mkswap "$ROOTMNT/swapfile" >/dev/null

echo "$HOSTNAME" > "$ROOTMNT/etc/hostname"
cat > "$ROOTMNT/etc/hosts" <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 $HOSTNAME
EOF
cp "$ROOTMNT/usr/share/zoneinfo/$TIMEZONE" "$ROOTMNT/etc/localtime"
echo "$TIMEZONE" > "$ROOTMNT/etc/timezone"
cat >> "$ROOTMNT/etc/locale.gen" <<'EOF'
en_US.UTF-8 UTF-8
en_US ISO-8859-1
EOF
if [ "${ACCESS_OS_SERIAL_CONSOLE:-0}" = 1 ]; then
	mkdir -p "$ROOTMNT/etc/default"
	echo 'GRUB_CMDLINE_LINUX="console=ttyS0,115200n8"' >> "$ROOTMNT/etc/default/grub"
fi

log "binding /proc, /sys, /dev for the chroot phase"
mount --types proc /proc "$ROOTMNT/proc"
mount --rbind /sys "$ROOTMNT/sys"
mount --make-rslave "$ROOTMNT/sys"
mount --rbind /dev "$ROOTMNT/dev"
mount --make-rslave "$ROOTMNT/dev"

set +e

# ---------------------------------------------------------------- phase B
# The chroot phase is generated so the values above are baked in. It
# does NOT stop at the first failed step: it records every step's
# result in /root/access-os-install-status.txt and finishes with an
# overall exit code in /root/.access-os-install-rc, so a partial
# install is still bootable and inspectable.
cat > "$ROOTMNT/root/chroot-setup.sh" <<CHROOT_EOF
#!/bin/bash
source /etc/profile
export PS1="(access-os chroot) "
STATUS=/root/access-os-install-status.txt
: > "\$STATUS"
note() { echo "\$*" | tee -a "\$STATUS"; }
FAILURES=""
step() { # step <name> <command...>
	local name="\$1"; shift
	note "=== \$name"
	"\$@" 2>&1 | tee -a "\$STATUS"
	local rc=\${PIPESTATUS[0]}
	note "--- \$name rc=\$rc"
	if [ "\$rc" != 0 ]; then FAILURES="\$FAILURES \$name"; fi
	return 0
}

note "Access OS (Gentoo edition) chroot phase — \$(date)"

step select-profile eselect profile set "$PROFILE"
eselect profile show 2>&1 | tee -a "\$STATUS"
if [ "\$(readlink /etc/portage/make.profile)" != "/var/db/repos/access-os/profiles/default/linux/amd64/23.0/desktop/gnome/systemd/access-os" ]; then
	note "eselect did not land on the Access OS profile; linking directly"
	ln -snf /var/db/repos/access-os/profiles/default/linux/amd64/23.0/desktop/gnome/systemd/access-os /etc/portage/make.profile
fi

step locale-gen locale-gen
eselect locale set en_US.UTF-8 2>&1 | tee -a "\$STATUS" || true

step world-update emerge --getbinpkg --update --deep --newuse --with-bdeps=y --keep-going --backtrack=100 --autounmask-write --autounmask-continue @world
step kernel-bootloader emerge --getbinpkg sys-kernel/gentoo-kernel-bin sys-kernel/dracut sys-boot/grub
step access-os-set emerge --getbinpkg --keep-going --autounmask-write --autounmask-continue @access-os

note "=== overlay package merge check"
for atom in sys-apps/access-os-branding x11-themes/access-os-plymouth-theme \
	app-accessibility/piper-tts app-accessibility/piper-voice-en-us \
	app-misc/access-os-arcade-config app-misc/muse-cli \
	dev-util/blindpilot dev-util/codex-cli; do
	if ls -d /var/db/pkg/\$atom-* >/dev/null 2>&1; then
		note "MERGED \$atom"
	else
		note "MISSING \$atom"
		FAILURES="\$FAILURES missing:\$atom"
	fi
done

step create-user useradd -m -G wheel,audio,video -s /bin/bash "$USERNAME"
# Optional groups differ between stage3 vintages; add what exists.
for g in plugdev cdrom usb; do
	getent group "\$g" >/dev/null 2>&1 && usermod -aG "\$g" "$USERNAME"
done
echo "$USERNAME:$PASSWORD" | chpasswd
echo "root:$PASSWORD" | chpasswd
mkdir -p /etc/sudoers.d
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel

step enable-gdm systemctl enable gdm.service
step enable-networkmanager systemctl enable NetworkManager.service
step default-target systemctl set-default graphical.target

# Current systemd ships no systemd-machine-id-setup.service, so an
# absent /etc/machine-id is never created at boot -- and
# accounts-daemon aborts on startup without one, which crash-loops
# GDM (it cannot contact org.freedesktop.Accounts). Generate the
# machine-id here, at install time, like other installers do.
step machine-id systemd-machine-id-setup

if [ -f /usr/share/access-os-branding/identity/os-release ]; then
	cp /usr/share/access-os-branding/identity/os-release /usr/lib/os-release
	cp /usr/share/access-os-branding/identity/issue /etc/issue
	cp /usr/share/access-os-branding/identity/motd /etc/motd
	note "identity files applied over baselayout's"
else
	note "identity files NOT applied (branding package missing)"
	FAILURES="\$FAILURES identity"
fi

step grub-install-bios grub-install --target=i386-pc "$DISK"
step grub-install-efi grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=AccessOS --removable
step grub-mkconfig grub-mkconfig -o /boot/grub/grub.cfg

if [ -n "\$FAILURES" ]; then
	note "OVERALL: FAILURES:\$FAILURES"
	echo 1 > /root/.access-os-install-rc
else
	note "OVERALL: OK"
	echo 0 > /root/.access-os-install-rc
fi
CHROOT_EOF
chmod +x "$ROOTMNT/root/chroot-setup.sh"

log "entering chroot (this is the long phase: world update + @access-os)"
chroot "$ROOTMNT" /bin/bash /root/chroot-setup.sh
INSTALL_RC="$(cat "$ROOTMNT/root/.access-os-install-rc" 2>/dev/null || echo 1)"

# ---------------------------------------------------------------- phase C
log "cleaning up mounts"
rm -rf "$ROOTMNT/.install-downloads"
umount -R "$ROOTMNT/dev" "$ROOTMNT/sys" 2>/dev/null
umount "$ROOTMNT/proc" 2>/dev/null
umount "$ROOTMNT/boot/efi" 2>/dev/null
umount "$ROOTMNT" 2>/dev/null
sync

if [ "$INSTALL_RC" = 0 ]; then
	log "install complete — all steps OK (see /root/access-os-install-status.txt in the installed system)"
else
	log "install finished WITH FAILURES — see /root/access-os-install-status.txt in the installed system"
fi
exit "$INSTALL_RC"
