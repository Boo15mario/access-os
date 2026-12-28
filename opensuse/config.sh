#!/bin/bash

set -euxo pipefail

# Access OS — Tumbleweed edition config.sh (stage 1, 2026-12-19).
# Mirror of the Fedora tree's config.sh, reduced to the Desktop-Live
# profile: upstream Fedora's per-profile blocks (KDE/Cloud/Server/
# Vagrant/FEX/...) do not exist here, and the Fedora-specific Access
# OS blocks that depend on anaconda (the /boot population guard, the
# graphical-target post-script, /.buildstamp) are NOT ported — the
# Tumbleweed edition's installer is an open decision pending the
# Agama audit (see BUILD-NOTES.md). What IS ported, because it is
# distro-agnostic: the dconf system defaults, the os-release
# identity, the legal NOTICE, the Piper speech-dispatcher wiring
# (guarded on the installed default voice), the System76 DMI detector
# (guarded the same way), and the Plymouth theme selection (same).

#======================================
# Functions...
#--------------------------------------
test -f /.kconfig && . /.kconfig
test -f /.profile && . /.profile

#======================================
# Greeting...
#--------------------------------------
echo "Configure image: [$kiwi_iname]-[$kiwi_profiles]..."

#======================================
# Clear machine specific configuration
#--------------------------------------
## Clear machine-id on pre generated images
rm -f /etc/machine-id
echo 'uninitialized' > /etc/machine-id
## remove random seed, the newly installed instance should make its own
rm -f /var/lib/systemd/random-seed

#======================================
# Configure grub correctly
#--------------------------------------
## Same three defaults the Fedora config.sh writes; openSUSE's
## grub2 reads /etc/default/grub the same way.
echo "GRUB_DEFAULT=saved" >> /etc/default/grub
echo "GRUB_DISABLE_SUBMENU=true" >> /etc/default/grub
echo "GRUB_DISABLE_RECOVERY=true" >> /etc/default/grub

#======================================
# Delete & lock the root user password
#--------------------------------------
passwd -d root
passwd -l root

#======================================
# Setup default target
#--------------------------------------
## Access OS is a desktop system: the live image boots graphical.
systemctl set-default graphical.target

#======================================
# Access OS desktop customization
#--------------------------------------
# Everything below is the Access OS layer. It runs only for the
# Desktop-Live profile, the only profile in this stage.

if [[ "$kiwi_profiles" == *"Desktop"* ]]; then

# Access OS (2026-11-29, from the Fedora build): write the dconf
# system defaults (Breeze Dark theme/icons, dark style, orange
# accent, Orca on) and compile them. The files are written here
# rather than shipped in the root overlay for the same reason as on
# Fedora: the build sandbox stamps new overlay files with an xattr
# that KIWI's overlay rsync then cannot reconcile.
# Theme-name note: the values below are the Fedora build's. The
# Tumbleweed packages that carry them are gtk*-metatheme-breeze6
# (Breeze / Breeze-Dark GTK themes), kf6-breeze-icons (breeze /
# breeze-dark) and breeze6-cursors (breeze_cursors) — the theme
# NAMES are expected to match Fedora's, but that is a build-time
# verification item (BUILD-NOTES.md), not yet proven in a boot.
mkdir -p /etc/dconf/db/local.d
cat > /etc/dconf/profile/user <<'EOF_PROFILE'
user-db:user
system-db:local
system-db:site
system-db:distro
EOF_PROFILE
cat > /etc/dconf/db/local.d/00-access-os <<'EOF_KEYS'
# Access OS defaults (2026-11-29): Breeze Dark theme and icons,
# GNOME dark style with orange accent, Orca screen reader on at login.

[org/gnome/desktop/interface]
gtk-theme='Breeze-Dark'
icon-theme='breeze-dark'
cursor-theme='breeze_cursors'
color-scheme='prefer-dark'
accent-color='orange'

[org/gnome/desktop/a11y/applications]
screen-reader-enabled=true
EOF_KEYS
chmod 644 /etc/dconf/profile/user /etc/dconf/db/local.d/00-access-os
if [ -x /usr/bin/dconf ]; then
	dconf update || true
fi

# Access OS identity (2026-12-19; single owner decided
# 2026-12-21): /usr/lib/os-release is owned by the
# access-os-branding package (OBS home:Boo15mario:AccessOS,
# >= 1.1) — config.sh does not write it. The identity the
# package ships (ID=accessos, ID_LIKE="opensuse suse", the
# sanctioned "Based on openSUSE" tag-line) is what the openSUSE
# Trademark Guidelines call for; the openSUSE branding removal
# itself is done in teams/desktop.xml via the
# *-branding-upstream swap and the ignore list.

# Access OS Piper TTS (updated 2026-12-28): the speech-dispatcher
# module config is distro-agnostic — paths and the sd_generic
# mechanism are identical on openSUSE. piper-tts and the image voices
# come from OBS: piper-voice-en-us-ljspeech-medium (default) and
# piper-voice-en-us-john-medium. The oss "piper" package is the
# gaming-mouse tool, not the TTS. This block activates only if the
# default voice model and speech-dispatcher config are present.
# espeak-ng is untouched either way: its module stays registered
# and remains speech-dispatcher's fallback.
if [ -f /usr/share/piper/voices/en_US-ljspeech-medium.onnx ] && [ -f /etc/speech-dispatcher/speechd.conf ]; then
mkdir -p /etc/speech-dispatcher/modules
cat > /etc/speech-dispatcher/modules/piper.conf <<'EOF_PIPER_CONF'
# piper.conf -- Piper TTS output module for Speech Dispatcher, based on
# the generic plugin (sd_generic). Ported unchanged from the Fedora
# build (see that tree's config.sh for the full rationale: temp-file
# execution form, no GenericPunct* directives). The voice model pair
# is /usr/share/piper/voices/$VOICE.onnx with its .onnx.json config.

Debug 0

GenericExecuteSynth \
"printf %s '$DATA' | piper --model /usr/share/piper/voices/$VOICE.onnx -f $TMPDIR/piper-speak.wav && $PLAY_COMMAND $TMPDIR/piper-speak.wav"

GenericCmdDependency "piper"

AddVoice	"en"	"FEMALE1"		"en_US-ljspeech-medium"
AddVoice	"en"	"MALE1"		"en_US-john-medium"

DefaultVoice	"en_US-ljspeech-medium"
EOF_PIPER_CONF
chmod 644 /etc/speech-dispatcher/modules/piper.conf
if ! grep -q '^AddModule "piper"' /etc/speech-dispatcher/speechd.conf; then
  printf '\nAddModule "piper" "sd_generic" "piper.conf"\n' >> /etc/speech-dispatcher/speechd.conf
fi
if grep -q '^# *DefaultModule' /etc/speech-dispatcher/speechd.conf; then
  sed -i 's|^# *DefaultModule.*|DefaultModule piper|' /etc/speech-dispatcher/speechd.conf
elif grep -q '^DefaultModule' /etc/speech-dispatcher/speechd.conf; then
  sed -i 's|^DefaultModule.*|DefaultModule piper|' /etc/speech-dispatcher/speechd.conf
else
  printf 'DefaultModule piper\n' >> /etc/speech-dispatcher/speechd.conf
fi
fi

mkdir -p /usr/share/doc/access-os /etc/skel/Desktop
cat > /usr/share/doc/access-os/NOTICE <<'EOF_NOTICE'
Access OS — Based on openSUSE.

This software is modified openSUSE software combined with software
from other sources. It is not provided or supported by the openSUSE
Project. Official openSUSE software is available from the openSUSE
Project website: https://www.opensuse.org/

openSUSE and the openSUSE logos are trademarks of SUSE Software
Solutions Ireland Limited. Access OS is distributed under the
openSUSE Trademark Guidelines.
EOF_NOTICE
cp /usr/share/doc/access-os/NOTICE /etc/skel/Desktop/Access-OS-Notice.txt
chmod 644 /usr/share/doc/access-os/NOTICE /etc/skel/Desktop/Access-OS-Notice.txt

cat > /etc/skel/Desktop/Access-OS-Getting-Started.txt <<'EOF_START'
Welcome to Access OS.

Screen reader: Orca is installed and set to start at login. If it is
not speaking, press Super+Alt+S.
EOF_START
chmod 644 /etc/skel/Desktop/Access-OS-Getting-Started.txt

# Access OS System76 (2026-12-18, from the Fedora build): the
# detector script and unit are ported unchanged — the logic (read
# the DMI vendor string at every boot; enable+start the System76
# power services on System76 hardware, stop+disable+mask them
# anywhere else) is distro-agnostic. The System76 PACKAGES are not
# in Tumbleweed (BUILD-NOTES.md §Gaps), so the script exits
# immediately while system76-power.service does not exist; it
# becomes live the moment the OBS packages land, with no config
# change. The detector unit itself is enabled unconditionally.
mkdir -p /usr/libexec
cat > /usr/libexec/access-os-system76-detect <<-'EOF_S76_DETECT'
#!/bin/bash
# Access OS System76 hardware detector (2026-12-18).
#
# The System76 power services (com.system76.PowerDaemon and
# system76-power, from the System76 driver set in the image) only make
# sense on System76 hardware. This script runs at every boot via
# access-os-system76-detect.service and is idempotent:
#
#   - DMI vendor/product matches System76 (System76's DMI vendor
#     string is "System76", read from /sys/class/dmi/id/sys_vendor):
#     unmask, enable and start the System76 power services.
#   - Anything else: stop, disable and mask them, so the machine uses
#     the distribution's default power stack exactly as stock.
services="com.system76.PowerDaemon.service system76-power.service"

# Tumbleweed edition guard: the System76 packages are pending OBS
# builds. Without the services installed there is nothing to manage.
if [ ! -e /usr/lib/systemd/system/system76-power.service ] && \
   [ ! -e /etc/systemd/system/system76-power.service ]; then
	exit 0
fi

vendor=""
if [ -r /sys/class/dmi/id/sys_vendor ]; then
	vendor=$(cat /sys/class/dmi/id/sys_vendor)
fi
product=""
if [ -r /sys/class/dmi/id/product_name ]; then
	product=$(cat /sys/class/dmi/id/product_name)
fi

case "$vendor $product" in
*System76*)
	for unit in $services; do
		systemctl unmask "$unit" || true
		systemctl enable "$unit" || true
		systemctl start "$unit" || true
	done
	;;
*)
	for unit in $services; do
		systemctl stop "$unit" || true
		systemctl disable "$unit" || true
		systemctl mask "$unit" || true
	done
	;;
esac
exit 0
EOF_S76_DETECT
chmod 755 /usr/libexec/access-os-system76-detect
cat > /usr/lib/systemd/system/access-os-system76-detect.service <<-'EOF_S76_UNIT'
[Unit]
Description=Access OS System76 hardware detector
Documentation=file:/usr/libexec/access-os-system76-detect

[Service]
Type=oneshot
ExecStart=/usr/libexec/access-os-system76-detect
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF_S76_UNIT
chmod 644 /usr/lib/systemd/system/access-os-system76-detect.service
# Enable the detector itself (not the System76 services). Same
# belt-and-braces pattern as the Fedora build: systemctl in the
# KIWI chroot can be unreliable at enable time, so the wants
# symlink is also created directly.
systemctl enable access-os-system76-detect.service || true
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/access-os-system76-detect.service \
	/etc/systemd/system/multi-user.target.wants/access-os-system76-detect.service

# Access OS Plymouth theme (2026-11-30, from the Fedora build):
# Boo15mario's own theme (theme name access-os-boot) as the default
# boot theme — but the access-os-plymouth-theme package is a COPR
# package on Fedora and needs an OBS build here, so the theme is
# selected only if its payload is present. Until then the image
# keeps the stock spinner from plymouth-branding-upstream.
if [ -d /usr/share/plymouth/themes/access-os-boot ]; then
mkdir -p /etc/plymouth
cat > /etc/plymouth/plymouthd.conf <<-'EOF_PLY'
[Daemon]
Theme=access-os-boot
ShowDelay=0
DeviceTimeout=8
EOF_PLY
chmod 644 /etc/plymouth/plymouthd.conf
fi

# NOT ported from the Fedora config.sh, deliberately:
# - Waydroid service enable: the waydroid package is not in
#   Tumbleweed (BUILD-NOTES.md §Gaps); the Getting Started text
#   above therefore has no Waydroid section either.
# - The /boot population guard and BLS normalization: those defend
#   against anaconda reading an unpopulated live /boot; KIWI's own
#   boot setup owns /boot here, and the installer is undecided.
# - The anaconda post-script and /.buildstamp: anaconda-specific.
# - SELinux booleans: openSUSE's default MAC is AppArmor, not
#   SELinux; nothing to port.

fi # end of Desktop-only Access OS customization block

exit 0
