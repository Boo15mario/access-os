"""Making the installed root an Access OS system.

After zypper has laid the package set into the target root, three
things remain: /etc/fstab, the Access OS configuration layer, and a
bootloader.  The configuration layer is the tree's own
``config.sh`` — the same script KIWI runs when building the live
image — executed inside a chroot with the KIWI variables stubbed
(``kiwi_profiles``, ``kiwi_iname``), so the live image and the
installed system can never drift apart.  When the installer runs
without the tree (bundled definition), a built-in fallback applies
the same user-visible essentials: the os-release identity, the
dconf defaults with Orca on, the legal NOTICE, a locked root
account, and the graphical target.

User creation, hostname, timezone, locale and the bootloader are
the installer's own steps, generated here as one chroot script so
they run (and fail) as a unit.
"""

from __future__ import annotations

import os

FALLBACK_OS_RELEASE = """NAME="Access OS"
PRETTY_NAME="Access OS (Tumbleweed) — Based on openSUSE"
ID=accessos
ID_LIKE="opensuse suse"
VERSION="Tumbleweed"
VERSION_ID="tumbleweed"
HOME_URL="https://boo15mario.com/"
SUPPORT_URL="https://boo15mario.com/"
BUG_REPORT_URL="https://boo15mario.com/"
"""

FALLBACK_NOTICE = """Access OS — Based on openSUSE.

This software is modified openSUSE software combined with software
from other sources. It is not provided or supported by the openSUSE
Project. Official openSUSE software is available from the openSUSE
Project website: https://www.opensuse.org/

openSUSE and the openSUSE logos are trademarks of SUSE Software
Solutions Ireland Limited. Access OS is distributed under the
openSUSE Trademark Guidelines.
"""

FALLBACK_DCONF = """# Access OS defaults: Breeze Dark theme and icons, GNOME dark
# style with orange accent, Orca screen reader on at login.

[org/gnome/desktop/interface]
gtk-theme='Breeze-Dark'
icon-theme='breeze-dark'
cursor-theme='breeze_cursors'
color-scheme='prefer-dark'
accent-color='orange'

[org/gnome/desktop/a11y/applications]
screen-reader-enabled=true
"""


def fstab_text(plan, uuids: dict) -> str:
    header = ("# Access OS — installed by accessos-install\n"
              "# <device> <mountpoint> <type> <options> <dump> <pass>\n")
    return header + "\n".join(plan.fstab_lines(uuids)) + "\n"


def customize_script(plan, config_sh_path: str = None) -> str:
    """The shell script run inside a chroot in the target root.
    User credentials arrive through the environment
    (ACCESSOS_USER_PASSWORD), never through files the installer
    writes."""
    s = plan.settings
    lines = ["#!/bin/bash", "set -e", ""]
    if config_sh_path:
        lines += [
            "# The tree's own config.sh, with the KIWI variables "
            "stubbed:",
            "# the installed system gets exactly the configuration "
            "the live",
            "# image gets, from the same source.",
            "export kiwi_iname=AccessOS kiwi_profiles=Desktop-Live",
            "bash /tmp/access-os-config.sh || "
            "echo 'warning: config.sh reported a problem' >&2",
            "",
        ]
    else:
        lines += [
            "# No KIWI tree was available: apply the built-in "
            "Access OS layer",
            "# (mirrors the distro-agnostic blocks of config.sh).",
            "cat > /usr/lib/os-release <<'EOF_OSREL'",
            FALLBACK_OS_RELEASE.rstrip("\n"),
            "EOF_OSREL",
            "mkdir -p /etc/dconf/db/local.d /usr/share/doc/access-os "
            "/etc/skel/Desktop",
            "printf 'user-db:user\\nsystem-db:local\\nsystem-db:site\\n"
            "system-db:distro\\n' > /etc/dconf/profile/user",
            "cat > /etc/dconf/db/local.d/00-access-os <<'EOF_DCONF'",
            FALLBACK_DCONF.rstrip("\n"),
            "EOF_DCONF",
            "cat > /usr/share/doc/access-os/NOTICE <<'EOF_NOTICE'",
            FALLBACK_NOTICE.rstrip("\n"),
            "EOF_NOTICE",
            "cp /usr/share/doc/access-os/NOTICE "
            "/etc/skel/Desktop/Access-OS-Notice.txt",
            "printf 'Welcome to Access OS.\\n\\nScreen reader: Orca "
            "is installed and set to start at login. If it is not "
            "speaking, press Super+Alt+S.\\n' > "
            "/etc/skel/Desktop/Access-OS-Getting-Started.txt",
            "command -v dconf >/dev/null && dconf update || true",
            "passwd -d root || true",
            "passwd -l root || true",
            "systemctl set-default graphical.target || true",
            "rm -f /etc/machine-id && echo uninitialized > "
            "/etc/machine-id",
            "rm -f /var/lib/systemd/random-seed",
            "",
        ]
    lines += [
        "# Installer-owned settings: identity, user, bootloader.",
        "printf '%%s\\n' '%s' > /etc/hostname" % s.hostname,
        "ln -sf /usr/share/zoneinfo/%s /etc/localtime" % s.timezone,
        "printf 'LANG=%s\\n' > /etc/locale.conf" % s.locale,
        "printf 'KEYMAP=%s\\n' > /etc/vconsole.conf" % s.keytable,
        # The installer's sudo design puts the user in wheel, but
        # current Tumbleweed only creates that group when the
        # system-group-wheel package is installed, and it is not
        # in this package set — useradd -G wheel died on exactly
        # that in the Dec 23 VM re-proof.  Create the group when
        # it is absent instead of depending on the set having it.
        "getent group wheel >/dev/null 2>&1 || "
        "groupadd --system wheel",
        "id '%s' >/dev/null 2>&1 || useradd -m -G wheel '%s'"
        % (s.username, s.username),
        "printf '%%s:%%s\\n' '%s' \"$ACCESSOS_USER_PASSWORD\" | "
        "chpasswd" % s.username,
        "mkdir -p /etc/sudoers.d",
        "printf '%%wheel ALL=(ALL:ALL) ALL\\n' > "
        "/etc/sudoers.d/access-os-installer",
        "chmod 440 /etc/sudoers.d/access-os-installer",
        # Networking is an install-time decision on openSUSE:
        # the systemd presets this package set ships enable the
        # display manager and the desktop services but neither
        # network stack, and nothing else in the install enables
        # NetworkManager - the Dec 23 branding 1.2 VM proof found
        # the installed system booting with NetworkManager
        # disabled and the NIC down.  Access OS installs
        # NetworkManager, so enable it here, in the
        # installer-owned tail, so the config.sh path and the
        # fallback path both get it.  NetworkManager-wait-online
        # goes with it so network-online.target waits for a real
        # connection (the first-boot units order on it).  The
        # wants symlinks are the belt-and-braces half - the
        # pattern config.sh uses for the System76 detector -
        # because systemctl in the chroot can be unreliable at
        # enable time.
        "systemctl enable NetworkManager.service "
        "NetworkManager-wait-online.service || true",
        "mkdir -p /etc/systemd/system/multi-user.target.wants "
        "/etc/systemd/system/network-online.target.wants",
        "ln -sf /usr/lib/systemd/system/NetworkManager.service "
        "/etc/systemd/system/multi-user.target.wants/"
        "NetworkManager.service",
        "ln -sf /usr/lib/systemd/system/"
        "NetworkManager-wait-online.service "
        "/etc/systemd/system/network-online.target.wants/"
        "NetworkManager-wait-online.service",
        "dracut --regenerate-all --force || "
        "echo 'warning: initrd regeneration reported a problem' >&2",
    ]
    if plan.firmware == "efi":
        lines += [
            "if command -v shim-install >/dev/null; then",
            "  shim-install --config-file=/boot/grub2/grub.cfg",
            "else",
            "  grub2-install --target=x86_64-efi "
            "--efi-directory=/boot/efi --bootloader-id=AccessOS",
            "fi",
        ]
    else:
        lines.append(
            "grub2-install --target=i386-pc '%s'"
            % plan.system_disk.path)
    lines += [
        "grub2-mkconfig -o /boot/grub2/grub.cfg",
        "",
    ]
    return "\n".join(lines)


def find_config_sh(description_dir: str = None) -> str:
    """The tree's config.sh, if the tree is where the installer
    expects it (the parent of the installer directory, or the
    explicitly given description dir)."""
    candidates = []
    if description_dir:
        candidates.append(os.path.join(description_dir, "config.sh"))
    installer_dir = os.path.dirname(os.path.dirname(
        os.path.abspath(__file__)))
    candidates.append(os.path.join(os.path.dirname(installer_dir),
                                   "config.sh"))
    for cand in candidates:
        if os.path.isfile(cand):
            return cand
    return None
