#!/bin/bash

set -euxo pipefail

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
# Set SELinux booleans
#--------------------------------------
if [[ "$kiwi_profiles" == *"KDE"* ]]; then
	## Fixes KDE Plasma, see rhbz#2058657. Scoped to KDE profiles
	## only (Hermes review 2026-12-18, Stage 3 #9): no other desktop
	## needs this SELinux relaxation, so it is no longer applied to
	## nearly every profile.
	setsebool -P selinuxuser_execmod 1
fi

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
if [[ "$kiwi_profiles" != *"Container"* ]] && [[ "$kiwi_profiles" != *"FEX"* ]] && [[ "$kiwi_profiles" != *"WSL"* ]]; then
	## Works around issues with grub-bls
	## See: https://github.com/OSInside/kiwi/issues/2198
	echo "GRUB_DEFAULT=saved" >> /etc/default/grub
	## Disable submenus to match Fedora
	echo "GRUB_DISABLE_SUBMENU=true" >> /etc/default/grub
	## Disable recovery entries to match Fedora
	echo "GRUB_DISABLE_RECOVERY=true" >> /etc/default/grub
	if [[ "$kiwi_profiles" == *"Disk"* ]]; then
		## Write `menu_auto_hide=1` into grubenv to match Fedora anaconda installs
		## Set boot_indeterminate to avoid displaying the grub menu on first boot
		if [[ "$kiwi_profiles" != *"Server"* ]] && [[ "$kiwi_profiles" != *"Cloud"* ]]; then
			grub2-editenv /boot/grub2/grubenv set menu_auto_hide=1 boot_indeterminate=1
		fi
	fi
fi

#======================================
# Resize root partition on first boot
#--------------------------------------

if [[ "$kiwi_profiles" == *"Disk"* ]]; then
	mkdir -p /etc/repart.d/
	cat > /etc/repart.d/50-root.conf << EOF
[Partition]
Type=root
EOF
fi

#======================================
# Delete & lock the root user password
#--------------------------------------
if [[ "$kiwi_profiles" == *"Cloud"* ]] || [[ "$kiwi_profiles" == *"Disk"* ]] || [[ "$kiwi_profiles" == *"Live"* ]] || [[ "$kiwi_profiles" == *"WSL"* ]]; then
	passwd -d root
	passwd -l root
fi

#======================================
# Setup default services
#--------------------------------------

if [[ "$kiwi_profiles" == *"Live"* ]]; then
	## Configure livesys session
	if [[ "$kiwi_profiles" == *"GNOME"* ]]; then
		echo 'livesys_session="gnome"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"KDE"* ]]; then
		echo 'livesys_session="kde"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"Budgie"* ]]; then
		echo 'livesys_session="budgie"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"Cinnamon"* ]]; then
		echo 'livesys_session="cinnamon"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"COSMIC"* ]]; then
		echo 'livesys_session="cosmic"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"i3"* ]]; then
		echo 'livesys_session="i3"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"LXDE"* ]]; then
		echo 'livesys_session="lxde"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"LXQt"* ]]; then
		echo 'livesys_session="lxqt"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"MATE_Compiz"* ]]; then
		echo 'livesys_session="mate"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"MiracleWM"* ]]; then
		echo 'livesys_session="miraclewm"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"Sway"* ]]; then
		echo 'livesys_session="sway"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"SoaS"* ]]; then
		echo 'livesys_session="soas"' > /etc/sysconfig/livesys
	fi
	if [[ "$kiwi_profiles" == *"Xfce"* ]]; then
		echo 'livesys_session="xfce"' > /etc/sysconfig/livesys
	fi
fi

#======================================
# Setup firstboot initial setup
#--------------------------------------

if [[ "$kiwi_profiles" == *"Disk"* ]]; then
	if [[ "$kiwi_profiles" != *"GNOME"* ]] && [[ "$kiwi_profiles" != *"KDE"* ]] && [[ "$kiwi_profiles" != *"COSMIC"* ]]; then
		## Enable initial-setup
		systemctl enable initial-setup.service
		## Enable reconfig mode
		touch /etc/reconfigSys
	fi
fi

#======================================
# Setup default target
#--------------------------------------
if [[ "$kiwi_profiles" != *"Container"* ]] && [[ "$kiwi_profiles" != *"FEX"* ]]; then
	if [[ "$kiwi_profiles" == *"Desktop"* ]]; then
		systemctl set-default graphical.target
	else
		systemctl set-default multi-user.target
	fi
fi

#======================================
# Setup default customizations
#--------------------------------------

if [[ "$kiwi_profiles" == *"Disk"* ]]; then
	# Find the architecture we are on
	installarch=$(uname -m)
	# Setup Raspberry Pi firmware
	if [[ $installarch == "aarch64" ]]; then
		cp -a /usr/share/uboot/rpi_arm64/u-boot.bin /boot/efi/rpi-u-boot.bin
	fi
fi

if [[ "$kiwi_profiles" == *"Server"* ]]; then
	# Trigger lvm-devices-import.path and .service to create
	# a new /etc/lvm/devices/system.devices for the root VG.
	rm -f /etc/lvm/devices/system.devices
	touch /etc/lvm/devices/auto-import-rootvg
fi

if [[ "$kiwi_profiles" == *"Azure"* ]]; then
cat > /etc/ssh/sshd_config.d/50-client-alive-interval.conf << EOF
ClientAliveInterval 120
EOF

cat >> /etc/chrony.conf << EOF
# Azure's virtual time source:
# https://docs.microsoft.com/en-us/azure/virtual-machines/linux/time-sync#check-for-ptp-clock-source
refclock PHC /dev/ptp_hyperv poll 3 dpoll -2 offset 0
EOF

# Support Azure's accelerated networking feature; without this the network fails
# to come up. It may need adjustments for additional drivers in the future.
cat > /etc/NetworkManager/conf.d/99-azure-unmanaged-devices.conf << EOF
# Ignore SR-IOV interface on Azure, since it's transparently bonded
# to the synthetic interface
[keyfile]
unmanaged-devices=driver:mlx4_core;driver:mlx5_core
EOF

# Configure DHCP timeout for Azure to retry indefinitely during VM provisioning
cat > /etc/NetworkManager/conf.d/99-azure-dhcp-timeout.conf << EOF
# Azure requires VMs to attempt DHCP for at least 300 seconds during provisioning,
# as that's the upper bound of how long Azure waits to make networking available.
# NetworkManager's ipv4.dhcp-timeout setting accepts 2147483647 as a special value
# representing infinity, which ensures DHCP keeps retrying indefinitely. This is
# more robust than a fixed timeout and matches systemd-networkd's default behavior.
# Both IPv4 and IPv6 are configured to prepare for IPv6-only scenarios.
# Reference: https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
[connection]
ipv4.dhcp-timeout=2147483647
ipv6.dhcp-timeout=2147483647
EOF
fi

if [[ "$kiwi_profiles" == *"GCE"* ]]; then
cat <<EOF > /etc/NetworkManager/conf.d/gcp-mtu.conf
# In GCP it is recommended to use 1460 as the MTU.
# Set it to 1460 for all connections.
# https://cloud.google.com/network-connectivity/docs/vpn/concepts/mtu-considerations
[connection]
ethernet.mtu = 1460
EOF
fi

if [[ "$kiwi_profiles" == *"Vagrant"* ]]; then
sed -e 's/.*UseDNS.*/UseDNS no/' -i /etc/ssh/sshd_config
mkdir -m 0700 -p ~vagrant/.ssh
cat > ~vagrant/.ssh/authorized_keys << EOKEYS
ssh-rsa AAAAB3NzaC1yc2EAAAABIwAAAQEA6NF8iallvQVp22WDkTkyrtvp9eWW6A8YVr+kz4TjGYe7gHzIw+niNltGEFHzD8+v1I2YJ6oXevct1YeS0o9HZyN1Q9qgCgzUFtdOKLv6IedplqoPkcmF0aYet2PkEDo3MlTBckFXPITAMzF8dJSIFo9D8HfdOV0IAdx4O7PtixWKn5y2hMNG0zQPyUecp4pzC6kivAIhyfHilFR61RGL+GPXQ2MWZWFYbAGjyiYJnAmCP3NOTd0jMZEnDkbUvxhMmBYSdETk1rRgm+R4LOzFUGaHqHDLKLX+FIPKcF96hrucXzcWyLbIbEgE98OHlnVYCzRdK8jlqm8tehUc9c9WhQ== vagrant insecure public key
EOKEYS
chmod 600 ~vagrant/.ssh/authorized_keys
chown -R vagrant:vagrant ~vagrant/.ssh/

cat > /etc/sudoers.d/vagrant << EOSUDOER
## Ensure the vagrant user always can use sudo
Defaults:vagrant !requiretty
vagrant ALL=(ALL) NOPASSWD: ALL
EOSUDOER
chmod 600 /etc/sudoers.d/vagrant

cat > /etc/ssh/sshd_config.d/10-vagrant-insecure-rsa-key.conf <<EOF
# For now the vagrant insecure key is an rsa key
# https://github.com/hashicorp/vagrant/issues/11783
PubkeyAcceptedKeyTypes=+ssh-rsa
EOF

# Further suggestion from @purpleidea (James Shubin) - extend key to root users as well
mkdir -m 0700 -p /root/.ssh
cp /home/vagrant/.ssh/authorized_keys /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
chown -R root:root /root/.ssh
fi

# https://bugzilla.redhat.com/show_bug.cgi?id=2356069
if [[ "$kiwi_profiles" == *"Container"* ]] && [[ "$kiwi_profiles" != *"Init"* ]]; then
	if [[ -f /usr/lib/tmpfiles.d/rootfiles.conf ]]; then
		systemd-tmpfiles --create /usr/lib/tmpfiles.d/rootfiles.conf
	fi
fi

if [[ "$kiwi_profiles" == *"Container"* ]] || [[ "$kiwi_profiles" == *"FEX"* ]]; then
	# Set install langs macro so that new rpms that get installed will
	# only install langs that we limit it to.
	LANG="en_US"
	echo "%_install_langs $LANG" > /etc/rpm/macros.image-language-conf

	# https://bugzilla.redhat.com/show_bug.cgi?id=1727489
	echo 'LANG="C.UTF-8"' >  /etc/locale.conf

	# https://bugzilla.redhat.com/show_bug.cgi?id=1400682
	echo "Import RPM GPG key"
	releasever=$(rpm --eval '%{?fedora}')

	# When building ELN containers, we don't have the %{fedora} macro
	if [ -z $releasever ]; then
		releasever=eln
	fi

	rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-fedora-$releasever-primary

	echo "# fstab intentionally empty for containers" > /etc/fstab

	# Remove machine-id on pre generated images
	rm -f /etc/machine-id
	touch /etc/machine-id

	echo "# resolv placeholder" > /etc/resolv.conf
	chmod 644 /etc/resolv.conf

	# Remove extraneous files
	rm -rf /tmp/*

	# https://pagure.io/atomic-wg/issue/308
	printf "tsflags=nodocs\n" >>/etc/dnf/dnf.conf

	if [[ "$kiwi_profiles" == *"Base-Generic-Minimal"* ]]; then
		# remove some random help txt files
		rm -fv /usr/share/gnupg/help*.txt

		# Pruning random things
		rm /usr/lib/rpm/rpm.daily
		rm -rfv /usr/lib64/nss/unsupported-tools/  # unsupported

		# Statically linked crap
		rm -fv /usr/sbin/{glibc_post_upgrade.x86_64,sln}
		ln /usr/bin/ln usr/sbin/sln

		# Remove some dnf info
		rm -rfv /var/lib/dnf

		# don't need icons
		rm -rfv /usr/share/icons/*

		#some random not-that-useful binaries
		rm -fv /usr/bin/pinky

		# we lose presets by removing /usr/lib/systemd but we do not care
		rm -rfv /usr/lib/systemd
	fi
	if [[ "$kiwi_profiles" == *"Toolbox"* ]]; then
		# Remove macros.image-language-conf file
		rm -f /etc/rpm/macros.image-language-conf

		# Remove 'tsflags=nodocs' line from dnf.conf
		sed -i '/tsflags=nodocs/d' /etc/dnf/dnf.conf
	fi
fi

if [[ "$kiwi_profiles" == *"Jam"* ]]; then
# Override boot configuration in Anaconda to enable threaded IRQs
cat > /usr/share/anaconda/post-scripts/85-jam-threadirqs.ks << THREADIRQS_EOF
%post

echo "Enable threaded IRQs"
grubby --update-kernel=ALL --args="threadirqs"
%end
THREADIRQS_EOF

# Override new user configuration to add audio groups
sed -e "s/UserGroups=.*/UserGroups=wheel,jackuser,audio/" -i /etc/xdg/plasmasetuprc

# Override livesys-kde settings
cat >> /var/lib/livesys/livesys-session-extra << EOF

#setup kickoff favorites
/bin/mkdir -p /etc/skel/.config

JAMFAVORITES=/usr/share/applications/firefox.desktop,/usr/share/applications/mozilla-thunderbird.desktop,/usr/share/applications/studio-controls.desktop,/usr/share/applications/ardour6.desktop,/usr/share/applications/carla.desktop,/usr/share/applications/org.kde.konsole.desktop,/usr/share/applications/org.kde.dolphin.desktop,/usr/share/applications/systemsettings.desktop
JAMFAVORITESLIVE=/usr/share/applications/liveinst.desktop,\$JAMFAVORITES

cat <<FOE  >> /etc/skel/.config/kickoffrc
[Favorites]
FavoriteURLs=\$JAMFAVORITES
FOE

/usr/sbin/usermod -a -G jackuser,audio liveuser
EOF
fi

if [[ "$kiwi_profiles" == *"Robotics"* ]]; then

# Extend the post-configuration from the live-desktop, set default shortcuts to IDEs
cat >> /var/lib/livesys/livesys-session-extra << EOF
# disable screensaver locking
cat >> /usr/share/glib-2.0/schemas/org.gnome.desktop.screensaver.gschema.override << FOE
[org.gnome.desktop.screensaver]
lock-enabled=false
FOE

# and hide the lock screen option
cat >> /usr/share/glib-2.0/schemas/org.gnome.desktop.lockdown.gschema.override << FOE
[org.gnome.desktop.lockdown]
disable-lock-screen=true
FOE

# make the installer show up
if [ -f /usr/share/applications/liveinst.desktop ]; then
  # Show harddisk install in shell dash
  sed -i -e 's/NoDisplay=true/NoDisplay=false/' /usr/share/applications/liveinst.desktop ""
  # need to move it to anaconda.desktop to make shell happy
  mv /usr/share/applications/liveinst.desktop /usr/share/applications/anaconda.desktop

  cat >> /usr/share/glib-2.0/schemas/org.gnome.shell.gschema.override << FOE
[org.gnome.shell]
favorite-apps=['org.mozilla.firefox.desktop', 'org.qt-project.qtcreator.desktop', 'arduino.desktop', 'gnome-terminal.desktop','nautilus.desktop', 'anaconda.desktop']
FOE

fi

# rebuild schema cache with any overrides we installed
glib-compile-schemas /usr/share/glib-2.0/schemas

EOF

fi

if [[ "$kiwi_profiles" == *"Design_suite"* ]]; then
# Add link to lists of tutorials
cat >> /usr/share/applications/list-design-tutorials.desktop << FOE
[Desktop Entry]
Name=List of design tutorials
GenericName=List of Tutorials for Designers
Comment=Reference of Design Related Tutorials
Exec=xdg-open https://fedoraproject.org/wiki/Design_Suite/Tutorials
Type=Application
Icon=applications-graphics
Categories=Graphics;Documentation;
FOE
chmod a+x /usr/share/applications/list-design-tutorials.desktop

# Add information about Fedora Design Suite
cat >> /usr/share/applications/fedora-design-suite.desktop << FOE
[Desktop Entry]
Name=Design Suite Info
GenericName=About Design Suite
Comment=Wiki page of Design Suite
Exec=xdg-open https://fedoraproject.org/wiki/Design_Suite
Type=Application
Icon=applications-internet
Categories=Documentation;
FOE
chmod a+x /usr/share/applications/fedora-design-suite.desktop

# Add information about Fedora Design Team
cat >> /usr/share/applications/fedora-design-team.desktop << FOE
[Desktop Entry]
Name=Design Team Info
GenericName=About Design Team
Comment=Documentation about Design Team
Exec=xdg-open https://docs.fedoraproject.org/en-US/design/
Type=Application
Icon=applications-internet
Categories=Documentation;
FOE
chmod a+x /usr/share/applications/fedora-design-team.desktop

# Use Powerline in bash
cat >>  /etc/profile.d/powerline-shell.sh << FOE
# Enable powerline daemon
if [ -f `which powerline-daemon` ]; then
  powerline-daemon -q
  POWERLINE_BASH_CONTINUATION=1
  POWERLINE_BASH_SELECT=1
  . /usr/share/powerline/bash/powerline.sh
fi
FOE
chmod 644 /etc/profile.d/powerline-shell.sh
# End powerline override

# Override the favorite desktop application in Dash
cat >> /usr/share/glib-2.0/schemas/org.gnome.shell.gschema.override << FOE
[org.gnome.shell]
favorite-apps=['org.mozilla.firefox.desktop', 'shotwell.desktop', 'gimp.desktop', 'darktable.desktop', 'krita.desktop', 'inkscape.desktop', 'blender.desktop', 'libreoffice-writer.desktop', 'scribus.desktop', 'kdenlive.desktop', 'nautilus.desktop', 'anaconda.desktop', 'list-design-tutorials.desktop']
FOE

# Rebuild schema cache with any overrides we installed
glib-compile-schemas /usr/share/glib-2.0/schemas
fi

if [[ "$kiwi_profiles" == *"SoaS"* ]]; then
# Get proper release naming in the control panel
cat >> /boot/olpc_build << EOF
Sugar on a Stick
EOF
cat /etc/fedora-release >> /boot/olpc_build

# Set the default Plymouth theme to the Sugar Desktop one
/usr/sbin/plymouth-set-default-theme sugar

# Fix https://bugzilla.redhat.com/show_bug.cgi?id=2239137
cat > /etc/xdg/autostart/xfce-polkit.desktop <<EOF
[Desktop Entry]
Type=Application
Name=xfce-polkit
Exec=/usr/libexec/xfce-polkit
EOF

fi

#======================================
# Set the WSL name for ELN
#--------------------------------------
if [[ "$kiwi_profiles" == *"WSL"* ]] && [[ "$kiwi_iname" == *"ELN"* ]]; then
wsl-setup --name Fedora-ELN
fi

#======================================
# Access OS WM Edition session wiring (2026-12-17)
#--------------------------------------
# The WM edition logs in with greetd + waygreet (not GDM) and runs
# the MiracleWM session with the Access OS GTK shell. The files
# written here mirror Boo15mario/access-os-config's wm/ subtree,
# which is the source of truth for their contents; they are seeded
# via heredocs (this tree's rule for new image files) until an
# access-os-config-wm package exists in the COPR to install them.
# systemctl in the KIWI chroot proved unreliable at enable time
# (see the Waydroid note above), so the wants symlink is also
# created directly.
systemctl enable greetd.service || true
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/greetd.service \
	/etc/systemd/system/multi-user.target.wants/greetd.service

# systemd applies the preset policy on first boot, and Fedora's
# presets disable every unit no preset file mentions: in the
# first WM ISO (2026-12-23) that deleted the hand-made wants
# symlinks for greetd.service, access-os-shutdown-sound.service
# and default.target, so greetd never started at boot. Ship a
# preset that enables the WM login stack so the enablement
# survives preset application. The same file ships in the
# access-os-config-wm package as an owned file
# (usr/lib/systemd/system-preset/99-access-os.preset in its
# source tree); keep the two copies identical.
mkdir -p /usr/lib/systemd/system-preset
cat > /usr/lib/systemd/system-preset/99-access-os.preset <<'EOF_PRESET'
# Access OS WM edition -- keep the greetd login stack enabled.
#
# Fedora's preset policy disables every unit no preset file
# mentions when systemd applies presets on first boot. The
# first WM ISO (2026-12-23) enabled greetd and the shutdown
# sound only with hand-made wants symlinks, and the first-boot
# preset application deleted them, so greetd never started.
# Listing the units here makes the enablement survive preset
# application on live and installed systems alike.
enable greetd.service
enable access-os-shutdown-sound.service
enable waydroid-container.service
EOF_PRESET
chmod 644 /usr/lib/systemd/system-preset/99-access-os.preset

mkdir -p /etc/greetd
cat > /etc/greetd/config.toml <<'EOF_GREETD'
# greetd configuration for Access OS WM edition
# Uses waygreet as the greeter for accessibility-first login.
# The user session it starts is the MiracleWM session
# (wayland-sessions/miracle-wm.desktop from the miracle-wm package),
# configured by ~/.config/miracle-wm/config.yaml (seeded from
# etc/skel/.config/miracle-wm/config.yaml in this overlay).

[terminal]
vt = 1

[default_session]
# waygreet runs inside cage, wrapped in dbus-run-session for proper
# D-Bus portal/AT-SPI initialization (required for Orca screen reader).
# The command is the access-os-greeter-session wrapper (from
# access-os-config-wm): it starts the boot-sound helper in the
# background -- the helper waits for this session's PipeWire socket
# and plays the system boot sound -- and then execs waygreet, so the
# greeter itself is unchanged and never delayed by the sound.
command = "dbus-run-session cage -s -- /usr/libexec/access-os-greeter-session"
user = "greetd"
EOF_GREETD
# NOTE: no [initial_session] block is written here, for live
# images either. The first WM ISO (2026-12-23) appended a root
# "sleep infinity" initial session for live builds, on the theory
# that livesys would handle autologin; in the smoke test greetd
# opened that session on vt1 and the greeter never launched
# (deleting the block live made greetd start the greeter at
# once). The greeter IS the live image's login path: the live
# user signs in through waygreet exactly as on an installed
# system. This matches the packaged configuration in
# access-os-config-wm, which has never carried an initial
# session for installed systems (Hermes review 2026-12-18).
cat > /etc/greetd/waygreet.toml <<'EOF_WAYGREET'
# waygreet configuration for Access OS WM edition
# Accessibility-first greeter for greetd

[accessibility]
# Start Orca screen reader automatically when waygreet loads.
# Orca is started as a subprocess of waygreet so it inherits the
# correct WAYLAND_DISPLAY and AT-SPI bus environment variables.
start_orca = true

# Enable PipeWire audio services via systemd user session.
enable_audio = true

[appearance]
# High contrast mode for better visibility.
high_contrast = false

# Font scale factor (1.0 = default, 1.5 = 50% larger).
font_scale = 1.0
EOF_WAYGREET
chmod 644 /etc/greetd/config.toml /etc/greetd/waygreet.toml

mkdir -p /etc/skel/.config/miracle-wm
cat > /etc/skel/.config/miracle-wm/config.yaml <<'EOF_MIRACLE'
# Access OS WM edition -- default MiracleWM session configuration.
#
# Modelled on the configuration staged for the Orca-tested GTK shell
# prototype (Fedora 45 Miracle spin, miracle-wm 0.11, tested
# 2026-12-17): same stock keys and values, with these changes --
#
#   * The stock shell is NOT started. DankMaterialShell (QuickShell)
#     is launched by the stock config from startup_apps via
#     /usr/libexec/miracle-wm-dms-session and exposes no AT-SPI tree
#     at all (its bar, dock and launcher are silent to Orca). The
#     Access OS GTK shell (wayshell) replaces it, and the two DMS
#     custom_actions (Super+D spotlight, Super+Shift+E powermenu)
#     go away with it.
#   * The wayshell panel needs gtk4-layer-shell initialised from
#     Python, which only works with the LD_PRELOAD form below
#     (prototype finding, 2026-12-17).
#   * Session daemons from the Access OS component set: waytray
#     (tray/status), waynotify (notifications), waysounds (sound
#     events). Binary names are the packaging contract for the
#     component packages (see the WM-EDITION.md packaging table in
#     Boo15mario/access-os).
#   * Orca autostarts with the session.
#   * Session sounds (2026-12-18): a login sound at session start
#     (a startup_apps one-shot running access-os-sound-play) and a
#     Super+Shift+E log-off action (access-os-logoff) that plays
#     the shutdown sound before ending the session. The matching
#     boot sound (at the greeter) and shutdown sound (a systemd
#     service) live in access-os-config-wm, not in this file.
#   * Volume/brightness keys change the level with wpctl /
#     brightnessctl and announce the new level through wayosd
#     (visual overlay + speech-dispatcher announcement). The command
#     forms are the ones documented in wayosd's README.
#
# custom_actions entries: {command, action: down, modifiers:
# [primary|shift|alt|ctrl...], key: KEY_<evdev name>} -- "primary"
# is Super/Logo. startup_apps entries: {command, restart_on_death}.

inner_gaps:
  x: 10
  y: 10
outer_gaps:
  x: 20
  y: 20
resize_jump: 50

default_action_overrides:
  - name: toggle_floating
    action: down
    modifiers:
      - primary
      - shift
    key: KEY_SPACE

custom_actions:
  # Access OS launcher (wayshell). Super+A -- Super+D was the silent
  # DMS spotlight bind; A is free and was the bind the prototype
  # verified end to end with Orca.
  - command: wayshell-launcher
    action: down
    modifiers:
      - primary
    key: KEY_A
  # Terminal.
  - command: miracle-wm-sensible-terminal
    action: down
    modifiers:
      - primary
    key: KEY_ENTER
  # Lock the session (waylock).
  - command: waylock
    action: down
    modifiers:
      - primary
      - shift
    key: KEY_L
  # Log off (access-os-logoff). Super+Shift+E was the stock DMS
  # powermenu bind, freed when DMS went away. The action plays the
  # shutdown sound (the same sound as system shutdown), then ends
  # the session.
  - command: /usr/libexec/access-os-logoff
    action: down
    modifiers:
      - primary
      - shift
    key: KEY_E
  # Volume up / down / mute, announced by wayosd.
  - command: sh -c 'wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+; wayosd volume $(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk "{printf \"%d\", \$2*100}")'
    action: down
    modifiers: []
    key: KEY_VOLUMEUP
  - command: sh -c 'wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-; wayosd volume $(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk "{printf \"%d\", \$2*100}")'
    action: down
    modifiers: []
    key: KEY_VOLUMEDOWN
  - command: sh -c 'wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle; wayosd volume $(wpctl get-volume @DEFAULT_AUDIO_SINK@ | awk "{printf \"%d\", \$2*100}")'
    action: down
    modifiers: []
    key: KEY_MUTE
  # Brightness up / down, announced by wayosd.
  - command: sh -c 'brightnessctl set 5%+ >/dev/null; wayosd brightness $(brightnessctl -m | awk -F, "{gsub(/%/,\"\",\$4); print \$4}")'
    action: down
    modifiers: []
    key: KEY_BRIGHTNESSUP
  - command: sh -c 'brightnessctl set 5%- >/dev/null; wayosd brightness $(brightnessctl -m | awk -F, "{gsub(/%/,\"\",\$4); print \$4}")'
    action: down
    modifiers: []
    key: KEY_BRIGHTNESSDOWN

startup_apps:
  # Access OS panel (wayshell). The LD_PRELOAD form is required for
  # gtk4-layer-shell to initialise from Python; without it the panel
  # silently degrades to a plain tiled window (prototype finding).
  - command: env LD_PRELOAD=/usr/lib64/libgtk4-layer-shell.so.0 wayshell-panel
    restart_on_death: true
  # System tray and status modules (waytray daemon; the client window
  # is opened on demand and is fully Orca-readable).
  - command: waytray-daemon
    restart_on_death: true
  # Notification daemon (freedesktop Notifications spec, AT-SPI
  # integrated popups and history).
  - command: waynotify
    restart_on_death: true
  # Sound events for window/workspace changes (MiracleWM IPC).
  - command: waysounds
    restart_on_death: true
  # Login sound, played once when the session starts: Alek's
  # login.wav from access-os-config, installed as
  # /usr/share/sounds/access-os/login.wav by access-os-config-wm.
  # The helper waits briefly for the session's PipeWire socket.
  # restart_on_death stays false -- it is a one-shot sound, not a
  # daemon, and must not replay.
  - command: /usr/libexec/access-os-sound-play --wait-for-audio 15 login
    restart_on_death: false
  # Screen reader. Orca also has its own xdg autostart entry gated on
  # the GNOME screen-reader setting; listing it here makes the WM
  # session start it unconditionally.
  - command: orca
    restart_on_death: true

border:
  size: 2
  color: 0x00ffff99
  focus_color: 0xff00ffff
EOF_MIRACLE
chmod 644 /etc/skel/.config/miracle-wm/config.yaml

# Session sounds (2026-12-18): the boot / login / shutdown / log-off
# sound hooks from access-os-config-wm. The three helper scripts and
# the shutdown-sound unit are text, so they are seeded here like the
# other WM files above; the sound files themselves are binary and
# are delivered by the access-os-config-wm package under
# /usr/share/sounds/access-os/ (the player helper falls back to the
# freedesktop sound theme's service-login / service-logout files
# when a sound file is not installed yet). The unit is enabled with
# a direct wants symlink, the same belt-and-braces pattern as
# greetd above.
mkdir -p /usr/libexec
cat > /usr/libexec/access-os-sound-play <<'EOF_SOUNDPLAY'
#!/bin/sh
# access-os-sound-play -- play an Access OS WM edition session sound.
#
#   access-os-sound-play [--wait-for-audio SECONDS] EVENT
#
# EVENT is one of: system-boot, login, system-shutdown.
#
# The sounds live in /usr/share/sounds/access-os/ (see the README
# there for provenance and how to replace them). If a file is missing
# there, the matching freedesktop sound-theme file is used instead,
# so a partially installed system still makes a sound. Playback
# tries, in order, pw-play, paplay, sox `play` and aplay, moving to
# the next player when one fails, so the same helper works in a
# PipeWire user session (greeter, login) and in the system context
# of the shutdown service. In system context there is no session
# XDG_RUNTIME_DIR; if a user session's audio socket exists the
# helper points at it, because during shutdown the session's audio
# server may still be alive.
#
# --wait-for-audio is for session contexts (greeter, session start):
# the audio server's socket may not exist yet when the first sound
# is due, so the helper polls for it for up to SECONDS first. The
# wait is skipped when there is no XDG_RUNTIME_DIR (system context).
#
# Every play is logged in the waysounds style: a line
#   access-os-sounds: PLAY <event> file=<file> player=<player> rc=<rc>
# goes to stderr and to the journal (logger, tag access-os-sounds),
# and is appended to the file named by $ACCESS_OS_SOUNDS_LOG when
# that is set (the shutdown service sets it to
# /var/log/access-os-sounds.log, so a shutdown play leaves a record
# that survives the reboot).
#
# This script ALWAYS exits 0: a missing file, a missing player or a
# failed play must never break boot, login, log off or shutdown.

WAIT=0
if [ "${1:-}" = "--wait-for-audio" ]; then
    WAIT=${2:-0}
    shift 2
fi
EVENT=${1:-}

SOUND_DIR=/usr/share/sounds/access-os
FD_DIR=/usr/share/sounds/freedesktop/stereo
case "$EVENT" in
    system-boot)
        FILE=$SOUND_DIR/system-boot.oga
        FALLBACK=$FD_DIR/service-login.oga ;;
    login)
        FILE=$SOUND_DIR/login.wav
        FALLBACK=$FD_DIR/service-login.oga ;;
    system-shutdown)
        FILE=$SOUND_DIR/system-shutdown.oga
        FALLBACK=$FD_DIR/service-logout.oga ;;
    *)
        echo "access-os-sounds: unknown event '${EVENT}'" >&2
        exit 0 ;;
esac
[ -f "$FILE" ] || FILE=$FALLBACK

log() {
    echo "access-os-sounds: $*" >&2
    logger -t access-os-sounds -- "$*" 2>/dev/null || :
    if [ -n "${ACCESS_OS_SOUNDS_LOG:-}" ]; then
        printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" \
            >> "$ACCESS_OS_SOUNDS_LOG" 2>/dev/null || :
    fi
}

if [ ! -f "$FILE" ]; then
    log "PLAY $EVENT file=$FILE MISSING (no sound played)"
    exit 0
fi

# System context (the shutdown service): no session XDG_RUNTIME_DIR
# is set, so pw-play/paplay would not find an audio server. If a
# user session's PipeWire/Pulse socket exists, point at it -- during
# shutdown that server may still be alive, which gives the sound
# its best chance to actually be heard.
if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    for RD in /run/user/[0-9]*; do
        if [ -S "$RD/pipewire-0" ] || [ -S "$RD/pulse/native" ]; then
            XDG_RUNTIME_DIR=$RD
            export XDG_RUNTIME_DIR
            break
        fi
    done
fi

# In a user session the audio server (PipeWire / pipewire-pulse) may
# still be starting when the first sounds are due; wait briefly for
# its socket to appear.
case "$WAIT" in ''|*[!0-9]*) WAIT=0 ;; esac
if [ "$WAIT" -gt 0 ] && [ -n "${XDG_RUNTIME_DIR:-}" ]; then
    waited=0
    while [ ! -S "$XDG_RUNTIME_DIR/pipewire-0" ] \
       && [ ! -S "$XDG_RUNTIME_DIR/pulse/native" ]; do
        [ "$waited" -ge "$WAIT" ] && break
        sleep 1
        waited=$((waited + 1))
    done
fi

PLAYED=0
for PLAYER in pw-play paplay play aplay; do
    command -v "$PLAYER" >/dev/null 2>&1 || continue
    # Log the attempt BEFORE playing: if the caller (e.g. systemd
    # stopping the shutdown-sound unit) kills this script mid-play,
    # the invocation is still on record.
    log "ATTEMPT $EVENT file=$FILE player=$PLAYER"
    if command -v timeout >/dev/null 2>&1; then
        timeout 25 "$PLAYER" "$FILE" >/dev/null 2>&1
    else
        "$PLAYER" "$FILE" >/dev/null 2>&1
    fi
    RC=$?
    log "PLAY $EVENT file=$FILE player=$PLAYER rc=$RC"
    [ "$RC" -eq 0 ] && { PLAYED=1; break; }
done
[ "$PLAYED" -eq 1 ] || log "PLAY $EVENT file=$FILE player=none (no player succeeded)"
exit 0
EOF_SOUNDPLAY
cat > /usr/libexec/access-os-greeter-session <<'EOF_GREETER'
#!/bin/sh
# access-os-greeter-session -- greetd's greeter command for the
# Access OS WM edition.
#
# /etc/greetd/config.toml runs this inside cage under
# dbus-run-session, in place of waygreet directly. It starts the
# boot-sound helper in the background -- the helper waits for this
# greeter session's PipeWire socket (waygreet enables PipeWire audio
# and Orca in this same session) and then plays the system boot
# sound -- and immediately replaces itself with waygreet, so the
# greeter is never delayed or broken by the sound: if the sound
# cannot be played, nothing about the login screen changes.
( /usr/libexec/access-os-sound-play --wait-for-audio 20 system-boot \
    >/dev/null 2>&1 & )
exec waygreet "$@"
EOF_GREETER
cat > /usr/libexec/access-os-logoff <<'EOF_LOGOFF'
#!/bin/sh
# access-os-logoff -- the WM session's log-off action, bound to
# Super+Shift+E in the seeded MiracleWM configuration.
#
# Plays the shutdown sound (the same system-shutdown sound the
# shutdown service plays when the machine powers off, as set up at
# Alek's request, 2026-12-18), giving it a few seconds to be heard,
# and then ends the session. If the sound cannot be played, the log
# off still happens. Note the inherent limit: this plays because the
# session is ended through this action while its audio is still up.
# A session ended from outside (loginctl kill, compositor crash)
# cannot play a log-off sound -- its audio dies with it.
if command -v timeout >/dev/null 2>&1; then
    timeout 6 /usr/libexec/access-os-sound-play system-shutdown \
        >/dev/null 2>&1 || :
else
    /usr/libexec/access-os-sound-play system-shutdown \
        >/dev/null 2>&1 || :
fi

# End the session. Session-scoped only (Hermes review 2026-12-18,
# Stage 3 #10, same fix as the packaged access-os-logoff): other
# sessions belonging to the same user must never be touched, so
# there is deliberately no process-name-wide pgrep/pkill fallback.
# Primary path: ask this session's compositor to exit over its IPC.
if command -v miraclemsg >/dev/null 2>&1; then
    miraclemsg exit >/dev/null 2>&1 || :
    sleep 1
fi
# Fallback: terminate this session via loginctl.
if [ -n "${XDG_SESSION_ID:-}" ] \
   && command -v loginctl >/dev/null 2>&1; then
    # If the session is already gone, we are done.
    if loginctl show-session "$XDG_SESSION_ID" >/dev/null 2>&1; then
        loginctl terminate-session "$XDG_SESSION_ID" \
            >/dev/null 2>&1 || :
        sleep 1
    else
        exit 0
    fi
    # Last resort: signal only this session's leader process (the
    # compositor), resolved from loginctl -- never a name-wide kill.
    if loginctl show-session "$XDG_SESSION_ID" >/dev/null 2>&1; then
        leader=$(loginctl show-session "$XDG_SESSION_ID" \
            -p Leader --value 2>/dev/null) || leader=""
        case "$leader" in
            ''|*[!0-9]*) : ;;
            *) kill "$leader" >/dev/null 2>&1 || : ;;
        esac
    fi
fi
exit 0
EOF_LOGOFF
chmod 755 /usr/libexec/access-os-sound-play \
	/usr/libexec/access-os-greeter-session \
	/usr/libexec/access-os-logoff
cat > /usr/lib/systemd/system/access-os-shutdown-sound.service <<'EOF_SHUTDOWN_UNIT'
# Access OS shutdown sound.
#
# Started (and left running, doing nothing) at boot; when systemd
# stops it during the shutdown transaction, ExecStop plays the
# system shutdown sound. DefaultDependencies=no plus Before= the
# final targets makes the stop -- and therefore the sound -- happen
# at the start of the shutdown sequence, and TimeoutStopSec bounds
# the wait so a stuck player can never hold up poweroff (the sound
# itself is about 1.5 seconds). The player helper never fails the
# stop.
#
# The play runs as root, where there is no PipeWire session, so in
# practice it is heard through an ALSA player (sox `play` or aplay);
# every attempt is logged either way (journal, tag access-os-sounds,
# and /var/log/access-os-sounds.log).
[Unit]
Description=Play the Access OS shutdown sound
DefaultDependencies=no
Conflicts=shutdown.target
After=sound.target
Before=shutdown.target reboot.target poweroff.target halt.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/true
ExecStop=/usr/libexec/access-os-sound-play system-shutdown
TimeoutStopSec=8
Environment=ACCESS_OS_SOUNDS_LOG=/var/log/access-os-sounds.log

[Install]
WantedBy=multi-user.target
EOF_SHUTDOWN_UNIT
chmod 644 /usr/lib/systemd/system/access-os-shutdown-sound.service
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/access-os-shutdown-sound.service \
	/etc/systemd/system/multi-user.target.wants/access-os-shutdown-sound.service

#======================================
# WM wiring gate (Hermes review 2026-12-18, Stage 3 #3)
#--------------------------------------
# FAIL LOUDLY: greetd and the seeded MiracleWM session above are
# wired to executables that the Access OS WM component packages
# supply (waygreet, wayshell, waylock, waytray, waynotify,
# waysounds, wayosd, plus cage and miracle-wm). Until those COPR
# packages land in the image, building anyway would produce an
# image whose login screen and session cannot start. So verify
# every executable the wiring depends on -- the greeter command in
# /etc/greetd/config.toml, the helper this script seeded, and every
# command the seeded miracle-wm config.yaml invokes -- and fail
# the build, naming what is missing, instead of shipping a
# broken-login image. This intentionally makes the WM image build
# FAIL until the COPR packages land; that is the requested
# behavior.
access_os_wm_missing=""
for access_os_wm_exe in waygreet cage miracle-wm \
	wayshell-launcher wayshell-panel waylock waytray-daemon \
	waynotify waysounds wayosd; do
	if [ ! -x "/usr/bin/$access_os_wm_exe" ] && [ ! -x "/usr/libexec/$access_os_wm_exe" ]; then
		access_os_wm_missing="$access_os_wm_missing $access_os_wm_exe"
	fi
done
for access_os_wm_exe in access-os-greeter-session access-os-sound-play access-os-logoff; do
	if [ ! -x "/usr/libexec/$access_os_wm_exe" ]; then
		access_os_wm_missing="$access_os_wm_missing $access_os_wm_exe"
	fi
done
if [ -n "$access_os_wm_missing" ]; then
	echo "Access OS WM wiring gate FAILED: executables required by the greetd/MiracleWM session wiring are missing from the image:$access_os_wm_missing" >&2
	echo "The Access OS WM component packages (COPR boo15mario/access-os) must be packaged and included before this image can build; refusing to produce a broken-login image." >&2
	exit 1
fi
unset access_os_wm_missing access_os_wm_exe

#======================================
# Finalization steps
#--------------------------------------
# Inhibit the ldconfig cache generation unit, see rhbz2348669
touch -r "/usr" "/etc/.updated" "/var/.updated"

if [[ "$kiwi_profiles" == *"FEX"* ]]; then
	# Remove most things except libraries used by FEX and wine stuff.
	# Most binaries that are present in non-x86 architectures should be removed,
	# so they do not run under emulation.

	# rm mingw static libs and headers
	rm -rf /usr/{x86_64,i686}-w64-mingw32/sys-root/mingw/{lib,include}

	# rm everything in libexec
	rm -rf /usr/libexec

	# rm everything in /usr/share except wine and mesa related stuff
	find /usr/share -mindepth 1 -maxdepth 1 \
		\! -name wine -a \
		\! -name mesa-demos -a \
		\! -name drirc.d -a \
		\! -name vulkan \
		\! -name licenses \
		-exec rm -rf {} \;

	# rm everything in /etc except /etc/alternatives and ld stuff
	find /etc -mindepth 1 -maxdepth 1 \
		\! -name alternatives -a \
		\! -name 'ld.so*' -a \
		\! -name '*.kiwi' \
		-exec rm -rf {} \;

	# rm non-libs in lib/lib64
	rm -rf /usr/{lib,lib64}/{locale,tmpfiles.d,systemd,modprobe.d,kbd,cmake}
	rm -rf /usr/{lib,lib64}/python*

	# lib/clc and lib64/clc are identical, replace with a symlink
	rm -rf /usr/lib/clc
	ln -s ../lib64/clc /usr/lib/clc

	# rm sbin except for ldconfig, we don't even have root in some setups
	find /usr/sbin -mindepth 1 -maxdepth 1 \
		\! -name 'ldconfig' \
		-exec rm -rf {} \;

	# rm misc stuff
	rm -rf /usr/{include,games,local,src,tmp}

	# Finally, remove most binaries except Wine stuff, Mesa stuff, the shell,
	# path-related stuff, and system info tools.
	find /usr/bin -mindepth 1 -maxdepth 1 \
		\! -name 'wine*' -a \
		\! -name 'mango*' -a \
		\! -name notepad -a \
		\! -name 'msi*' -a \
		\! -name regedit -a \
		\! -name regsvr32 -a \
		\! -name 'vulkan*' -a \
		\! -name 'vk*' -a \
		\! -name clinfo -a \
		\! -name eglinfo -a \
		\! -name glxinfo -a \
		\! -name ulimit -a \
		\! -name ldd -a \
		\! -name env -a \
		\! -name sh -a \
		\! -name bash -a \
		\! -name ls -a \
		\! -name stat -a \
		\! -name dirname -a \
		\! -name realpath -a \
		\! -name readlink -a \
		\! -name basename -a \
		\! -name nproc -a \
		\! -name uname -a \
		\! -name arch -a \
		\! -name rm \
		-exec rm -rf {} \;

	# Do this last for obvious reasons.
	rm /usr/bin/rm
fi

# Access OS WM Edition (2026-12-17): no dconf defaults block here --
# that block in the main image's config.sh sets GNOME interface keys
# (Breeze theme, GNOME screen-reader-enabled), which do not apply to
# the MiracleWM session. Orca autostart for this edition is part of
# the seeded MiracleWM session configuration written by the WM
# session wiring block below.

# Access OS identity and legal notices (2026-11-30). Fedora's trademark
# guidelines require a remix that carries non-Fedora software to remove
# the fedora-release/fedora-logos packages (done in teams/workstation.xml
# via generic-release/generic-logos) and to display a prominent notice
# that the software is not provided or supported by the Fedora Project,
# pointing to where official Fedora software is available. Access OS is
# a Fedora Remix; the Fedora Remix secondary mark is used under those
# guidelines. The notice ships in the image (below) and must also appear
# at the point of download.
cat > /usr/lib/os-release <<'EOF_OSREL'
NAME="Access OS"
PRETTY_NAME="Access OS 45 WM Edition (Fedora Remix)"
ID=accessos
ID_LIKE=fedora
VERSION="45"
VERSION_ID=45
PLATFORM_ID="platform:f45"
VARIANT="WM Edition"
VARIANT_ID=wm
HOME_URL="https://boo15mario.com/"
SUPPORT_URL="https://boo15mario.com/"
BUG_REPORT_URL="https://boo15mario.com/"
EOF_OSREL
chmod 644 /usr/lib/os-release

# Access OS Build 7 (2026-12-06): the installer's displayed product name
# comes from /.buildstamp (pyanaconda/core/product.py reads it; the
# welcome spoke and hub title are parameterized from it). Builds 4-6
# shipped no .buildstamp at all (neither in the tree nor at the ISO
# root), so anaconda fell back to Product="anaconda". Ship one naming
# Access OS -- image-side product naming, per the fork legal audit.
cat > /.buildstamp <<'EOF_STAMP'
[Main]
Product=Access OS
Version=45
IsFinal=true
EOF_STAMP
chmod 644 /.buildstamp

# Access OS Build 9 (2026-12-12): Piper TTS as speech-dispatcher's
# default module, so Orca speaks through Piper out of the box.
# python3-piper-tts is Fedora 45's own package (/usr/bin/piper, on
# Fedora's onnxruntime); the voices are shipped under
# /usr/share/piper/voices/ by the COPR packages
# piper-voice-en-us-ljspeech-medium (default) and
# piper-voice-en-us-john-medium (updated 2026-12-28).
# The module config below is a speech-dispatcher 0.12.1 generic
# module (sd_generic) config, grounded in the shipped generic
# configs (mimic3-generic.conf for the shape, dtk-generic.conf for
# the execution pattern): sd_generic substitutes $VOICE (from
# AddVoice) and $PLAY_COMMAND (the player for the configured audio
# output). The synth command writes piper's WAV to a temp file and
# hands the file to $PLAY_COMMAND: piper 1.4.2 without -f plays
# audio itself instead of streaming (the Build 9 live test caught
# that), and even with -f - the stream-into-paplay form died in
# the module-child context while the temp-file form is proven.
# The GenericPunct* directives are omitted entirely -- 0.12.1's
# parser rejects empty arguments for them, even the shipped
# mimic3 file's own GenericPunctNone "" line. espeak-ng is NOT
# touched: its module stays registered and remains
# speech-dispatcher's hardcoded fallback if the piper module fails.
mkdir -p /etc/speech-dispatcher/modules
cat > /etc/speech-dispatcher/modules/piper.conf <<'EOF_PIPER_CONF'
# piper.conf -- Piper TTS output module for Speech Dispatcher, based on
# the generic plugin (sd_generic). Modelled on the shipped generic
# configs in speech-dispatcher 0.12.1 (Build 9 tree): mimic3-generic
# for the overall shape, dtk-generic for the temp-file pattern.
#
# Why a temp file: piper 1.4.2 with no output flag does NOT stream WAV
# to stdout -- it tries to play audio itself (needs ffplay) and
# otherwise writes output.wav into its working directory (Build 9 live
# test, piper.log). "-f -" does stream WAV to stdout (verified), but
# the $PLAY_COMMAND player could not be relied on to use it: for the
# pulse audio method $PLAY_COMMAND is "paplay -n speech-dispatcher-generic",
# and in the sd_generic child context that piped stream failed with
# "Failed to open audio file." (verified in chroot with Debug 1:
# subchild exit 1, module killed itself). So piper writes a WAV file under $TMPDIR -- the same
# pattern dtk-generic.conf uses -- and $PLAY_COMMAND plays the file.
# $PLAY_COMMAND is substituted by sd_generic with the player for the
# configured AudioOutputMethod (paplay for pulse, equivalents for
# pipewire/alsa), so playback stays audio-method independent.
#
# Install as: /etc/speech-dispatcher/modules/piper.conf
# Load from /etc/speech-dispatcher/speechd.conf with:
#   AddModule "piper"  "sd_generic"  "piper.conf"
#   DefaultModule piper

Debug 0

# $VOICE carries the model base name (see AddVoice below), so the
# model pair used is /usr/share/piper/voices/$VOICE.onnx with its
# config /usr/share/piper/voices/$VOICE.onnx.json, which piper finds
# automatically next to the .onnx (verified with piper 1.4.2).
GenericExecuteSynth \
"printf %s '$DATA' | piper --model /usr/share/piper/voices/$VOICE.onnx -f $TMPDIR/piper-speak.wav && $PLAY_COMMAND $TMPDIR/piper-speak.wav"

GenericCmdDependency "piper"

# Punctuation: no GenericPunct* directives. sd_generic only uses them
# to substitute $PUNCT into the synth command; this command does not
# use $PUNCT (piper has no punctuation flag and handles punctuation
# prosody itself), so the text passes through unchanged. The shipped
# mimic3/mary configs set GenericPunct* to their synthesizers' --punct
# flag values, and an empty-string argument is rejected by
# speech-dispatcher 0.12.1's parser ("Missing argument to option" --
# even mimic3's own GenericPunctNone "" triggers it when the module is
# loaded, verified in chroot), so setting all four to "" -- as a first
# version of this file did -- only produces parse errors. Omitting
# them is the parse-clean equivalent.

AddVoice	"en"	"FEMALE1"		"en_US-ljspeech-medium"
AddVoice	"en"	"MALE1"		"en_US-john-medium"

# DefaultVoice specifies which $VOICE string should be used if no
# voice is specified otherwise.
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

mkdir -p /usr/share/doc/access-os /etc/skel/Desktop
cat > /usr/share/doc/access-os/NOTICE <<'EOF_NOTICE'
Access OS is a Fedora Remix.

This software is modified Fedora software combined with software from
other sources. It is not provided or supported by the Fedora Project.
Official Fedora software is available from the Fedora Project website:
https://fedoraproject.org/

Fedora and the Infinity design logo are trademarks of Red Hat, Inc.
EOF_NOTICE
cp /usr/share/doc/access-os/NOTICE /etc/skel/Desktop/Access-OS-Notice.txt
chmod 644 /usr/share/doc/access-os/NOTICE /etc/skel/Desktop/Access-OS-Notice.txt

cat > /etc/skel/Desktop/Access-OS-Getting-Started.txt <<'EOF_START'
Welcome to Access OS WM Edition.

Screen reader: Orca is installed and starts with the MiracleWM
session. If it is not speaking, run: orca

The session: MiracleWM is a tiling window manager. Windows never
overlap; Super plus the arrow keys moves focus between them, and
the Access OS GTK shell provides the panel and launcher (the stock
QuickShell shell is not used -- it is not accessible).

    Super+A          open the application launcher
    Super+Enter      open a terminal
    Super+Shift+L    lock the screen
    Volume keys      change volume (the new level is spoken)
    Brightness keys  change brightness (the new level is spoken)

Android apps (Waydroid): Waydroid is installed, but it needs a one-time
setup that downloads the Android system images (about 1 GB, needs an
internet connection). In a terminal, run:

    sudo waydroid init

Then start Waydroid from the launcher. To use the TalkBack screen
reader inside Android, install "Android Accessibility Suite" and
"Speech Services by Google" from an APK source you trust, then enable
TalkBack under Android Settings > Accessibility.
EOF_START
chmod 644 /etc/skel/Desktop/Access-OS-Getting-Started.txt

# Waydroid (2026-11-30): enable the container service so Android works
# after the one-time `waydroid init`. The service itself pulls in
# dev-binderfs.mount via Wants=, so the mount needs no separate enable.
# systemctl in the KIWI chroot proved unreliable at enable time, so the
# wants symlink is also created directly.
systemctl enable waydroid-container.service || true
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/waydroid-container.service \
	/etc/systemd/system/multi-user.target.wants/waydroid-container.service

# Access OS Plymouth theme (2026-11-30): Boo15mario's own theme
# (access-os-plymouth-theme package, theme name access-os-boot) as the
# default boot theme. Written as the daemon config directly; the
# theme's assets were merged with the stock spinner assets by the
# package's %post during install.
mkdir -p /etc/plymouth
cat > /etc/plymouth/plymouthd.conf <<-'EOF_PLY'
[Daemon]
Theme=access-os-boot
ShowDelay=0
DeviceTimeout=8
EOF_PLY
chmod 644 /etc/plymouth/plymouthd.conf

# Access OS Build 6 fix, defect 1 (2026-12-05): guarantee /boot is
# populated in the image. Anaconda's live installer builds the list of
# kernels to set up on the installed system by globbing
# /boot/vmlinuz-* in the live image (pyanaconda live_os utils,
# get_kernel_version_list). If the image's /boot has no vmlinuz, that
# list is empty, anaconda never runs kernel-install on the target, and
# the installed /boot ends up with only the grub2 skeleton: no kernel,
# no initramfs, no BLS entries, unbootable. That is exactly what the
# Build 4 install produced (its anaconda journal: "The kernel version
# list is set to: []"), while the v2 and Build 3 images, whose /boot
# was populated at build time, installed fine. Normally kernel-core's
# install scriptlet populates /boot during KIWI prepare, but in Build
# 4's prepare it silently did not, and dnf never re-runs an installed
# package's scriptlet on a resumed prepare. So do it explicitly here:
# run kernel-install for every installed kernel, with a valid
# machine-id in place (kernel-install needs one to name the BLS
# entries; the build-time id is temporary, anaconda deletes these
# entries and regenerates them under the installed system's own
# machine-id, as the v2 install proved). Fail the build loudly if
# /boot is still not populated, so a broken image can never ship
# silently again. Full diagnosis:
# ~/workspace/your_files/access-os-build6-installer-fix-report.md
if [[ "$kiwi_profiles" != *"Container"* ]] && [[ "$kiwi_profiles" != *"FEX"* ]] && [[ "$kiwi_profiles" != *"WSL"* ]] && [ -d /usr/lib/modules ]; then
	for kver in /usr/lib/modules/*/; do
		kver=$(basename "$kver")
		[ -f "/usr/lib/modules/$kver/vmlinuz" ] || continue
		if [ ! -f "/boot/vmlinuz-$kver" ]; then
			## kernel-install silently does nothing without a valid
			## machine-id; config.sh set it to 'uninitialized' above,
			## so give it a real (temporary, build-time) one first.
			if ! grep -qE '^[0-9a-f]{32}$' /etc/machine-id; then
				tr -d '-' < /proc/sys/kernel/random/uuid > /etc/machine-id
			fi
			kernel-install add "$kver" "/usr/lib/modules/$kver/vmlinuz"
		fi
		if [ ! -f "/boot/vmlinuz-$kver" ] || ! ls /boot/loader/entries/*.conf > /dev/null 2>&1; then
			echo "Access OS Build 6 check FAILED: /boot is not populated for kernel $kver" >&2
			exit 1
		fi
	done
	## Access OS Build 9 fix (2026-12-12): normalize the BLS entry
	## paths. When kernel-core's scriptlet populated /boot during
	## the KIWI prepare (so the block above skipped its own
	## kernel-install run), kernel-install executed from the build
	## host with the image as installroot, and its loaderentry
	## plugin baked the image root's ABSOLUTE HOST PATH into the
	## entries: "linux /home/.../image-root/boot/vmlinuz-..." where
	## a real entry reads "linux /vmlinuz-...". Anaconda deletes and
	## regenerates these entries on install, so installs were never
	## affected, but the shipped image's entries were wrong, and
	## Build 9's tree check validates BLS content. Strip every
	## linux/initrd path down to its /boot-relative form, and fail
	## loudly if a path still does not resolve to a file in /boot.
	for bls in /boot/loader/entries/*.conf; do
		[ -f "$bls" ] || continue
		bls_tmp="$bls.acos-tmp"
		: > "$bls_tmp"
		while IFS= read -r bls_line || [ -n "$bls_line" ]; do
			bls_key="${bls_line%%[[:space:]]*}"
			case "$bls_key" in
			linux|initrd)
				bls_rest="${bls_line#"$bls_key"}"
				bls_rest="${bls_rest#"${bls_rest%%[![:space:]]*}"}"
				bls_val="${bls_rest%%[[:space:]]*}"
				bls_tail="${bls_rest#"$bls_val"}"
				case "$bls_val" in
				*/boot/*)
					bls_val="/${bls_val##*/boot/}"
					bls_line="$bls_key $bls_val$bls_tail"
					;;
				esac
				if [ ! -f "/boot$bls_val" ]; then
					echo "Access OS Build 9 check FAILED: BLS entry $bls points at missing file $bls_val" >&2
					exit 1
				fi
				;;
			esac
			printf '%s\n' "$bls_line" >> "$bls_tmp"
		done < "$bls"
		mv "$bls_tmp" "$bls"
	done
	## Restore the pristine state config.sh promises: the installed
	## system generates its own machine-id on first boot.
	echo 'uninitialized' > /etc/machine-id
fi

# Access OS Build 6 fix, defect 2 (2026-12-05): force the installed
# system to boot to graphical.target. Anaconda's services module sets
# the installed default target from the installer's own kickstart
# display settings: skipx (any text-mode or serial install) presets
# multi-user.target before the install even starts, and its fallback
# check for an installed display manager is then never consulted.
# Both the v2 and Build 4 installs flipped to multi-user this way,
# even though GDM is installed and the image itself defaults to
# graphical. Access OS is a desktop system, so the installed default
# is graphical no matter how the installer was run. Anaconda
# post-scripts run after its "Configure systemd default target" task
# in the install queue, so this setting wins. (Same mechanism the
# stock Jam profile uses above for its grubby tweak.)
mkdir -p /usr/share/anaconda/post-scripts
cat > /usr/share/anaconda/post-scripts/90-access-os-graphical-target.ks <<'EOF_POSTKS'
%post
# Access OS is a desktop system (GNOME + GDM): always boot the
# installed system to the graphical target, even when the install
# itself ran in text mode (which makes anaconda preset
# multi-user.target). See the Build 6 diagnosis report.
systemctl set-default graphical.target
%end
EOF_POSTKS
chmod 644 /usr/share/anaconda/post-scripts/90-access-os-graphical-target.ks

exit 0
