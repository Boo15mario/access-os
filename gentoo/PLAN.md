# Access OS — Gentoo edition plan

The Gentoo track of Access OS, started 2026-12-22. Sibling editions:
`fedora/` (shipping base) and `opensuse/` (Tumbleweed) in this repo.

## Layout

- **Overlay:** Boo15mario/boo15mario-gentoo-overlay — a dedicated
  repo, because a Portage overlay is a standalone artifact other
  Gentoo systems can add without this repo. Its repo name is
  **access-os** (recorded here as the decision: the GitHub repo name
  is too long for daily Portage use, and the overlay *is* Access OS).
- **This tree (`gentoo/`):** only this plan and `install.sh`, the
  scripted unattended installer, which registers the overlay from
  its GitHub repo at install time.

## Base profile choice

The Access OS profile
(`default/linux/amd64/23.0/desktop/gnome/systemd/access-os` in the
overlay) inherits Gentoo's **`default/linux/amd64/23.0/desktop/gnome/systemd`**
profile. Why:

- **GNOME** is the Access OS desktop on every edition (decided
  2026-10-06: the distro builds on the GNOME profile; the plain
  GNOME profile stays available for users who don't want the
  customization — here, that is simply the parent profile).
- **systemd** is what GNOME and GDM expect, and it matches the
  other editions' service model. (An OpenRC edition is not ruled
  out forever; it is a second profile, not this one.)
- The **desktop** stage3 (stage3-amd64-desktop-systemd) is the
  installer's starting point for the same reason.

The profile adds: the edition stack in the system set (GNOME, GDM,
NetworkManager, Plymouth, Orca, brltty, espeakup, speech-dispatcher,
PipeWire + WirePlumber, and the eight Access OS packages), PipeWire
as the sound server (`media-video/pipewire sound-server`), ~amd64
acceptance for the overlay's own packages, and Python 3.14 targets
(the edition's cadence, same as the Tumbleweed packages: bundled
wheels are cp314 builds).

## Naming

The edition is **Access OS**, tagline **"Based on Gentoo"** —
nominative wording in the same spirit as the sanctioned "Based on
openSUSE" line on the Tumbleweed edition. Gentoo's name and the
Gentoo "g" logo are trademarks of the Gentoo Foundation; the
edition uses neither as its own name or logo, and the branding
package's NOTICE says so.

## Gentoo-specific adaptations (vs. the other editions)

- **os-release ownership does not map 1:1.** On Tumbleweed the
  branding package *is* the distribution-release replacement and
  owns /usr/lib/os-release. On Gentoo, `sys-apps/baselayout` owns
  /usr/lib/os-release, /etc/issue and /etc/motd, and baselayout is
  not replaceable. So the Gentoo branding package ships the
  edition's identity files under
  `/usr/share/access-os-branding/identity/` and `install.sh`
  applies them over baselayout's copies after the merge. A
  baselayout fork is the durable route if this ever needs to be
  cleaner; it is deliberately not step one.
- **onnxruntime is vendored.** ::gentoo (and GURU) ship no
  onnxruntime package, which piper-tts needs at runtime. The
  piper-tts ebuild vendors the upstream PyPI wheel (1.32.0,
  cp314) into Piper's site-packages — the same vendoring pattern
  muse-cli already uses for its closure — with the wheel's
  checksum in the Manifest and its Python dependencies
  (numpy, sympy, protobuf, flatbuffers, coloredlogs) as regular
  ::gentoo dependencies.
- **Bootloader:** GRUB for both BIOS (i386-pc) and UEFI
  (x86_64-efi, removable-media path) so one image boots anywhere;
  kernel is `sys-kernel/gentoo-kernel-bin` (prebuilt, with its
  initramfs) to keep installs fast.
- **Binary packages:** installs use Gentoo's official binhost for
  ::gentoo packages (`--getbinpkg`); the overlay's own packages
  build from source (all small except piper-tts's bridge compile).

## The installer

`install.sh <disk>` — unattended, no prompts. GPT layout
(bios_boot + 512M ESP + ext4 root, 2G swapfile), stage3 desktop
systemd tarball (SHA512 verified against the official DIGESTS),
::gentoo snapshot, overlay registration, profile selection, world
update, kernel + GRUB, the @access-os set, a test user with sudo,
GDM + NetworkManager enabled, identity files applied. The chroot
phase never stops at the first failure: every step's result lands
in `/root/access-os-install-status.txt` in the installed system,
and the script's exit code reflects the overall result.

## Proof scope (first pass, 2026-12-22)

- Overlay and profile pushed; ebuilds carry Manifests generated
  from the same checksum-verified artifacts the other editions
  staged (SHA256 cross-checked against the packaging records
  before hashing).
- VM proof on hermes-boo: a Debian cloud image as the installer
  environment (hermes-boo has no root/sudo for a host-side loop
  install), running this repo's `install.sh` against a 48G virtio
  target disk under KVM, serial console captured to a log. Success
  criteria for the pass: stage3 extracted, profile selected,
  emerge verifiably progressing with packages completing. A
  boot-to-GDM test runs only if the install actually finishes;
  results are reported as observed, never assumed.

## Deferred decisions

- **Binhost for the overlay's own packages** (signed binpkgs on
  boo15mario.com) — worth it once installs are routine; the
  ::gentoo binhost already covers the heavy stack.
- **stage4 tarball / install ISO** — the scripted install comes
  first, like the other editions.
- **baselayout fork** for first-class os-release ownership (see
  adaptations above).
- **OpenRC profile variant**, arm64, and the Arcade profile's
  ES-DE stack (the arcade-config package is staged inert, exactly
  as on the other editions).
- **pkgcheck CI** for the overlay once a Gentoo host is in the
  regular rotation.
