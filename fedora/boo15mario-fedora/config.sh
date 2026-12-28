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

# DEVELOPMENT-ONLY PROFILES (Hermes review 2026-12-18, Stage 3 #1):
# the Vagrant profiles below use the standard, publicly known Vagrant
# credentials (the vagrant user's key and password). That is the
# Vagrant ecosystem contract for throwaway development boxes ONLY:
# these profiles must never be deployed or shared as general-purpose
# images. The insecure key is NOT copied into root's account and the
# vagrant user does NOT get passwordless sudo; standard Vagrant
# passwordless-sudo workflows will need the sudo password ("vagrant")
# instead -- that is the accepted tradeoff for not shipping an
# unrestricted root-equivalent credential.
if [[ "$kiwi_profiles" == *"Vagrant"* ]]; then
sed -e 's/.*UseDNS.*/UseDNS no/' -i /etc/ssh/sshd_config
mkdir -m 0700 -p ~vagrant/.ssh
cat > ~vagrant/.ssh/authorized_keys << EOKEYS
ssh-rsa AAAAB3NzaC1yc2EAAAABIwAAAQEA6NF8iallvQVp22WDkTkyrtvp9eWW6A8YVr+kz4TjGYe7gHzIw+niNltGEFHzD8+v1I2YJ6oXevct1YeS0o9HZyN1Q9qgCgzUFtdOKLv6IedplqoPkcmF0aYet2PkEDo3MlTBckFXPITAMzF8dJSIFo9D8HfdOV0IAdx4O7PtixWKn5y2hMNG0zQPyUecp4pzC6kivAIhyfHilFR61RGL+GPXQ2MWZWFYbAGjyiYJnAmCP3NOTd0jMZEnDkbUvxhMmBYSdETk1rRgm+R4LOzFUGaHqHDLKLX+FIPKcF96hrucXzcWyLbIbEgE98OHlnVYCzRdK8jlqm8tehUc9c9WhQ== vagrant insecure public key
EOKEYS
chmod 600 ~vagrant/.ssh/authorized_keys
chown -R vagrant:vagrant ~vagrant/.ssh/

# No passwordless sudo for the vagrant user (removed, Hermes review
# 2026-12-18, Stage 3 #1): sudo uses the vagrant user's XML-defined
# password, like any normal account.

cat > /etc/ssh/sshd_config.d/10-vagrant-insecure-rsa-key.conf <<EOF
# For now the vagrant insecure key is an rsa key
# https://github.com/hashicorp/vagrant/issues/11783
PubkeyAcceptedKeyTypes=+ssh-rsa
EOF

# The vagrant insecure key is deliberately NOT copied into root's
# authorized_keys (removed, Hermes review 2026-12-18, Stage 3 #1):
# root must not be reachable with a publicly known credential.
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

# Access OS desktop customization (Hermes review 2026-12-18, Stage 3
# #7): everything from here to the end of this block runs ONLY for the
# Workstation profiles, which are the profiles that supply its
# dependencies. In particular FEX builds must skip it: the FEX
# finalization above deletes nearly all of /usr/bin (including mkdir,
# cat and chmod), so running this block afterwards cannot succeed.
if [[ "$kiwi_profiles" == *"Workstation"* ]]; then

# Access OS (2026-11-29): write the dconf system defaults (Breeze Dark
# theme/icons, dark style, orange accent, Orca on) and compile them.
# The files are written here rather than shipped in the root overlay
# because the build sandbox stamps overlay files with an xattr that
# KIWI's overlay rsync then cannot reconcile (prepare fails, code 23).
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
PRETTY_NAME="Access OS 45 (Fedora Remix)"
ID=accessos
ID_LIKE=fedora
VERSION="45"
VERSION_ID=45
PLATFORM_ID="platform:f45"
VARIANT="Workstation"
VARIANT_ID=workstation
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
Welcome to Access OS.

Screen reader: Orca is installed and set to start at login. If it is
not speaking, press Super+Alt+S.

Android apps (Waydroid): Waydroid is installed, but it needs a one-time
setup that downloads the Android system images (about 1 GB, needs an
internet connection). In a terminal, run:

    sudo waydroid init

Then start Waydroid from the app list. To use the TalkBack screen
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

# Access OS System76 (2026-12-18): the System76 driver set is added to
# teams/workstation.xml (system76-power, system76-driver and friends
# from the szydell/system76 COPR), but the power services must only run
# on actual System76 hardware — everywhere else Fedora's default power
# stack stays in charge. So instead of enabling them unconditionally,
# ship a small detector: a script plus a oneshot unit that runs at
# every boot, reads the DMI vendor string, and enables+starts the
# System76 power services on System76 machines or disables/stops and
# masks them on anything else. The script is idempotent.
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
#     Fedora's default power stack exactly as stock Fedora would.
services="com.system76.PowerDaemon.service system76-power.service"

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
# belt-and-braces pattern as the Waydroid enable above.
systemctl enable access-os-system76-detect.service || true
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/access-os-system76-detect.service \
	/etc/systemd/system/multi-user.target.wants/access-os-system76-detect.service

# Access OS Flathub + Extension Manager (2026-12-23): Alek wants
# Extension Manager (com.mattjakeman.ExtensionManager, by Matt
# Jakeman, on Flathub) installed by default, with the Flathub remote
# enabled system-wide. This is deliberately a first-boot setup, not
# an image-time flatpak install: the KIWI build chroot has no
# guaranteed network path to Flathub, and an ostree pull in the
# middle of the image build would freeze the app and its GNOME
# platform runtime at build time. Instead config.sh ships a oneshot
# service that runs once the installed system is online: it adds the
# Flathub remote system-wide, installs the app as a system flatpak,
# and stamps /var/lib/access-os/flathub-setup.done on success. The
# stamp (and the unit's ConditionPathExists) makes later boots skip
# it; a failed attempt (no network yet) leaves no stamp and is
# retried on the next boot. The flatpak package itself is named in
# teams/workstation.xml so the setup cannot no-op on a missing
# runtime.
mkdir -p /usr/libexec
cat > /usr/libexec/access-os-flathub-setup <<-'EOF_FLATHUB_SETUP'
#!/bin/bash
# Access OS Flathub + Extension Manager first-boot setup (2026-12-23).
# Runs as root via access-os-flathub-setup.service. Idempotent: a
# successful run writes the stamp file and every later invocation
# exits immediately; a failed install exits non-zero without the
# stamp, so the service retries on the next boot.
set -u
stamp=/var/lib/access-os/flathub-setup.done
app=com.mattjakeman.ExtensionManager
if [ -e "$stamp" ]; then
	exit 0
fi
if [ ! -x /usr/bin/flatpak ]; then
	echo "access-os-flathub-setup: flatpak is not installed; nothing to do" >&2
	exit 0
fi
flatpak remote-add --system --if-not-exists flathub \
	https://dl.flathub.org/repo/flathub.flatpakrepo || exit 1
flatpak install --system --noninteractive -y flathub "$app" || exit 1
flatpak info --system "$app" >/dev/null 2>&1 || exit 1
mkdir -p "$(dirname "$stamp")"
touch "$stamp"
echo "access-os-flathub-setup: Flathub enabled system-wide; $app installed"
exit 0
EOF_FLATHUB_SETUP
chmod 755 /usr/libexec/access-os-flathub-setup
cat > /usr/lib/systemd/system/access-os-flathub-setup.service <<-'EOF_FLATHUB_UNIT'
[Unit]
Description=Access OS first-boot Flathub and Extension Manager setup
Documentation=file:/usr/libexec/access-os-flathub-setup
Wants=network-online.target
After=network-online.target nss-lookup.target
ConditionPathExists=!/var/lib/access-os/flathub-setup.done

[Service]
Type=oneshot
ExecStart=/usr/libexec/access-os-flathub-setup
RemainAfterExit=yes
TimeoutStartSec=1200

[Install]
WantedBy=multi-user.target
EOF_FLATHUB_UNIT
chmod 644 /usr/lib/systemd/system/access-os-flathub-setup.service
# Same belt-and-braces enable as the Waydroid and System76 units
# above: systemctl in the KIWI chroot proved unreliable at enable
# time, so the wants symlink is also created directly.
systemctl enable access-os-flathub-setup.service || true
mkdir -p /etc/systemd/system/multi-user.target.wants
ln -sf /usr/lib/systemd/system/access-os-flathub-setup.service \
	/etc/systemd/system/multi-user.target.wants/access-os-flathub-setup.service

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

fi # end of Workstation-only Access OS desktop customization block

exit 0
