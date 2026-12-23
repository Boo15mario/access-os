# Access OS — Tumbleweed edition: build notes (stage 1, 2026-12-19)

Staged by Kate at Boo15mario's direction (2026-12-19, after the
openSUSE legal brief). Local staging only — nothing pushed, no OBS
account actions, nothing published. The Fedora tree
(`~/workspace/fedora-custom-image/boo15mario-fedora/`, mirror
`~/workspace/access-os-repo/`) remains the shipping base; this is a
parallel flavour. This stage is **Desktop only** and **live ISO
only**: no Arcade profile, and the installer is a separate staged
piece, not yet part of the image (see §Installer).

## What was extracted from the Fedora tree

Access OS on Fedora is the upstream fedora-kiwi-descriptions tree
plus a concentrated custom layer:

- `teams/workstation.xml` — all of Boo15mario's package additions
  (vendor apps, virt stack, Breeze/Orca layer, his COPR packages,
  the Dec 18 media stack / System76 set / utilities, the
  GNOME-Desktop-scoped apps), the delete list
  (pipewire-config-raop, ffmpeg-free, fedora-release*/fedora-logos)
  and the branding ignores.
- `config.sh` — the Access OS blocks at the end: dconf defaults
  (Breeze-Dark, breeze-dark icons, breeze_cursors, prefer-dark,
  orange accent, Orca on at login), os-release identity, the
  Fedora Remix NOTICE, Piper speech-dispatcher wiring, the
  System76 DMI detector (script + oneshot unit), Plymouth theme
  selection, Waydroid service enable, plus anaconda-specific
  machinery (/.buildstamp, /boot population guard, graphical-target
  post-script).
- `repositories/custom.xml` — RPM Fusion free/nonfree/tainted,
  fedora-cisco-openh264, szydell/system76 COPR, boo15mario/access-os
  COPR, and the claude-code / tailscale / google-chrome / vivaldi
  vendor repos.
- Profiles: Workstation-Live / Workstation-Disk, both requiring
  GNOME-Desktop; the GNOME base itself comes from Fedora comps
  (workstation-product-environment and friends).

## How this tree mirrors it

| Fedora tree | This tree | Notes |
|---|---|---|
| `Fedora.kiwi` | `AccessOS.kiwi` | name `AccessOS`, specification "Access OS — Based on openSUSE", packagemanager zypper |
| `repositories/core-nonrawhide.xml` | `repositories/core.xml` | Tumbleweed oss + non-oss + update |
| `repositories/custom.xml` | `repositories/custom.xml` | Packman ↔ RPM Fusion; Cisco OpenH264 (same scheme); libdvdcss repo ↔ RPM Fusion tainted; vendor repos carried over; live OBS repo where the COPR element sits |
| `components/common.xml` | `components/common.xml` | comps collections → pattern packages |
| `components/boot.xml` | `components/boot.xml` | x86_64 only; kernel-default, grub2-x86_64-efi, shim, dracut |
| `components/desktops/common.xml` | `components/desktops/common.xml` | → patterns-base-basic_desktop |
| `components/desktops/gnome.xml` | `components/desktops/gnome.xml` | workstation-product-environment → patterns-gnome-gnome |
| `components/liveinstall.xml` | `components/live.xml` | live ISO type only — **no installer packages** (§Installer) |
| `components/users.xml` | `components/users.xml` | unchanged |
| `teams/workstation.xml` | `teams/desktop.xml` | profile Desktop-Live; package mapping in §Mapping |
| `config.sh` | `config.sh` | distro-agnostic Access OS blocks ported; anaconda/Fedora-only blocks dropped (listed in the file) |
| other teams/desktops, ELN, tmt, grub templates | — | upstream Fedora material with no Access OS content; not mirrored |

Image version is `0.1` (stage placeholder): Tumbleweed is rolling,
so unlike Fedora's `45` there is no upstream release number to
carry; the versioning scheme for this edition is an open item.

## Verification method

Every Tumbleweed name in the tree was checked on 2026-12-19
against the **live repository metadata** (primary.xml) of:

- Tumbleweed oss and non-oss — download.opensuse.org (via the
  ftp.gwdg.de mirror; 52,961 oss package names)
- Packman Essentials and Multimedia — ftp.gwdg.de packman tree
- Cisco OpenH264 repo — codecs.opensuse.org/openh264/openSUSE_Tumbleweed
- libdvdcss repo — opensuse-guide.org/repo/openSUSE_Tumbleweed

Vendor-repo packages (claude-code, google-chrome-stable,
vivaldi-stable) are not in openSUSE metadata by design — their RPM
repos are distro-agnostic and are carried over from the Fedora
build unchanged, keys to be verified at first build, as there.

## Package mapping — Fedora Desktop set → Tumbleweed

Result key: **same** = same name exists in a Tumbleweed-side repo;
**renamed** = exists under a different name / split / different
mechanism; **OBS** = not in Tumbleweed — needs an OBS build before
it can enter the image. "In tree" = present in
`teams/desktop.xml` in this stage.

### Vendor apps, virt, Access OS layer (Fedora teams/workstation.xml)

| Fedora | Tumbleweed | Result | In tree |
|---|---|---|---|
| claude-code | claude-code (vendor repo) | same | yes |
| google-chrome-stable | google-chrome-stable (vendor repo) | same | yes |
| tailscale | tailscale (**oss** — no vendor repo needed) | same | yes |
| virt-manager | virt-manager | same | yes |
| libvirt | libvirt-daemon + libvirt-daemon-qemu | renamed (split) | yes |
| qemu | qemu | same | yes |
| qemu-kvm | qemu-x86 (no separate package; `qemu-kvm` is a provides of it) | renamed | yes |
| qemu-img | qemu-img | same | yes |
| qemu-tools | qemu-tools | same | yes |
| qemu-guest-agent | qemu-guest-agent | same | yes |
| breeze-gtk | gtk2-metatheme-breeze6 + gtk3-metatheme-breeze6 + gtk4-metatheme-breeze6 | renamed (split) | yes |
| breeze-icon-theme | kf6-breeze-icons | renamed | yes |
| plasma-breeze | breeze6 | renamed | yes |
| (cursor theme, inside the Breeze set) | breeze6-cursors | renamed (split out) | yes |
| orca | orca | same | yes |
| generic-logos | *-branding-upstream set (see §Branding) | renamed (mechanism) | yes |
| generic-release | openSUSE-release stays; the access-os-branding package owns /usr/lib/os-release (since its 1.1; config.sh wrote it until 2026-12-21) | renamed (mechanism) | n/a |
| waydroid | — | **OBS** (not in Tumbleweed at all; packaged + staged 2026-12-22 with its gbinder chain — open item 3) | no (commented) |
| access-os-branding | access-os-branding (OBS project home:Boo15mario:AccessOS) | **OBS — built and wired in 2026-12-21** | yes |
| access-os-plymouth-theme | — | **OBS** (own package; config.sh selects the theme only if present) | no (commented) |
| python3-piper-tts | — | **OBS** (no Piper TTS in Tumbleweed; oss `piper` is the gaming-mouse UI — verified from its package summary) | no (commented as piper-tts) |
| piper-voice-en-us | — | **OBS** (own package; config.sh Piper wiring is present but guarded on the voice payload) | no (commented) |
| muse-cli | — | **OBS** (own package) | no (commented) |
| codex-cli | — | **OBS** (own package) | no (commented) |
| blindpilot | — | **OBS** (own package) | no (commented) |

### Media stack (Fedora, 2026-12-18 staging)

Packman is the RPM Fusion analogue: same legal shape as Fedora
(project excludes patent-encumbered codecs, a community repo
supplies them — brief §6). The Packman repos carry priority 90 in
`repositories/custom.xml` so their builds supersede the
codec-limited oss builds.

| Fedora | Tumbleweed | Result | In tree |
|---|---|---|---|
| ffmpeg (RPM Fusion) | ffmpeg (Packman build wins via repo priority; oss ffmpeg is the limited build — there is no ffmpeg-free) | same (source differs) | yes |
| gstreamer1-plugins-base | gstreamer-plugins-base | renamed | yes |
| gstreamer1-plugins-good | gstreamer-plugins-good | renamed | yes |
| gstreamer1-plugins-good-extras | gstreamer-plugins-good-extra | renamed | yes |
| gstreamer1-plugins-bad-free | gstreamer-plugins-bad | renamed | yes |
| gstreamer1-plugins-bad-free-extras | (inside gstreamer-plugins-bad; no separate package) | renamed (folded) | yes |
| gstreamer1-plugins-bad-freeworld | gstreamer-plugins-bad-codecs (Packman add-on) | renamed | yes |
| gstreamer1-plugins-ugly | gstreamer-plugins-ugly + gstreamer-plugins-ugly-codecs (Packman add-on) | renamed | yes |
| gstreamer1-plugin-openh264 | gstreamer-plugin-openh264 (Cisco OpenH264 repo) | renamed | yes |
| gstreamer1-libav | gstreamer-plugins-libav | renamed | yes |
| openh264 | openh264 (Cisco OpenH264 repo) | same (source differs) | yes |
| mozilla-openh264 | mozilla-openh264 (Cisco OpenH264 repo) | same (source differs) | yes |
| lame | lame (oss) | same | yes |
| lame-libs | libmp3lame0 | renamed | yes |
| libdvdcss (RPM Fusion tainted) | libdvdcss2 (libdvdcss repo) | renamed | yes |
| libaacs | libaacs0 (Packman Essentials) | renamed | yes |
| libbluray | libbluray4 | renamed | yes |
| libdvdnav | libdvdnav4 | renamed | yes |
| libdvdread | libdvdread8 | renamed | yes |
| faad2 | faad2 (oss) | same | yes |
| flac | flac | same | yes |
| opus-tools | opus-tools | same | yes |
| vorbis-tools | vorbis-tools | same | yes |
| wavpack | wavpack | same | yes |
| x264 | x264 (Packman Essentials) | same (source differs) | yes |
| x265 | x265 (Packman Essentials) | same (source differs) | yes |

Redistribution flag carried over from the Fedora tree unchanged:
libdvdcss + full codecs in a publicly distributed ISO are a gray
area — revisit before this edition's ISO is published.

### System76 set (Fedora, 2026-12-18 staging)

**None of the six exist in Tumbleweed oss/non-oss** (verified
against the primary metadata). The Fedora source is the
szydell/system76 COPR; no Tumbleweed counterpart repo was verified
(the OBS package search pages were not reachable from this
environment, so an OBS community project may exist — unverified,
treat as an OBS build item). The DMI detector script + unit ARE
ported in config.sh, with an early-exit guard so they stay inert
until the packages land.

**Staged 2026-12-22:** all six are now packaged for OBS (open
item 4), and their absence from Tumbleweed was re-verified the
same day against openSUSE:Factory and the oss binary metadata.

| Fedora | Tumbleweed | Result |
|---|---|---|
| system76-driver | — | **OBS** |
| system76-power | — | **OBS** |
| system76-firmware | — | **OBS** |
| firmware-manager | — | **OBS** |
| system76-acpi-dkms | — | **OBS** (KMP-vs-dkms decision resolved 2026-12-22: DKMS — see open item 4) |
| system76-io-dkms | — | **OBS** (same decision) |

### Utilities (Fedora, 2026-12-18 staging)

| Fedora | Tumbleweed | Result | In tree |
|---|---|---|---|
| gh | gh | same | yes |
| git | git | same | yes |
| rclone | rclone | same | yes |
| vlc | vlc (Packman build preferred via repo priority) | same (source differs) | yes |
| vivaldi-stable | vivaldi-stable (Vivaldi RPM repo, same as Fedora) | same | yes |

### GNOME-Desktop-scoped apps (Fedora, 2026-12-18)

All five keep their names and their GNOME-Desktop profile scoping.

| Fedora | Tumbleweed | Result | In tree |
|---|---|---|---|
| gnome-tweaks | gnome-tweaks | same | yes |
| gedit | gedit | same | yes |
| celluloid | celluloid | same | yes |
| caja | caja | same | yes |
| lxterminal | lxterminal | same | yes |

### Arcade set — later stage, mapped now

Not in this stage's tree (Desktop only). Notable: on Fedora,
emulationstation-de is Boo15mario's COPR package; on Tumbleweed it
is in oss proper.

| Fedora | Tumbleweed | Result |
|---|---|---|
| mame | mame (oss) | same |
| retroarch | retroarch (oss) | same |
| emulationstation-de | emulationstation-de (oss) | same (source differs) |
| access-os-arcade-config | — | **OBS** (own package) |

### Deletes and ignores

| Fedora | Tumbleweed | Notes |
|---|---|---|
| pipewire-config-raop (delete) | pipewire-config-raop (delete) | same name exists in oss; delete entry ported verbatim — AirPlay/RAOP stays out |
| ffmpeg-free (delete) | — | no such package/mechanism; the Packman repo priority is the counterpart |
| fedora-release-workstation, fedora-release, fedora-release-common, fedora-logos (delete + ignore) | the *-branding-openSUSE ignore list in teams/desktop.xml (18 entries) | openSUSE-release itself stays (it carries the release plumbing; the access-os-branding package owns the os-release content since its 1.1 — see §Branding for the shared-path consequence) |

### Base system (Fedora components → this tree's components)

| Fedora | Tumbleweed |
|---|---|
| comps `standard` | patterns-base-base |
| comps `hardware-support` | patterns-base-hardware |
| comps `fonts`/`multimedia`/`networkmanager-submodules`/`printing`/`guest-desktop-agents` | patterns-base-basic_desktop + the GNOME pattern (no 1:1 collections) |
| comps env `workstation-product-environment` | patterns-gnome-gnome |
| kernel / kernel-core / kernel-modules / kernel-modules-extra | kernel-default |
| grub2-efi-x64, grub2-pc, shim-signed-x64 | grub2-x86_64-efi, grub2-i386-pc, shim |
| dracut-live | dracut-kiwi-live |

### Counts

Of the 69 Fedora package entries in the Desktop set (incl. the
Arcade four and the System76 six): **33 map cleanly** under the
same name, **21 map renamed / split / by a different mechanism**,
**15 are gaps needing OBS builds** (waydroid; own packages
access-os-branding, access-os-plymouth-theme, access-os-arcade-config,
piper-voice-en-us, muse-cli, codex-cli, blindpilot; Piper TTS
itself; the six System76 packages). That was the stage-1 count:
the access-os-branding gap has since closed (see §Branding);
the other 14 remain open. **Update 2026-12-22:** the waydroid
gap and the six System76 gaps are now packaged and staged for
OBS (open items 3 and 4); they close when the uploads build
and the image entries are uncommented.

## Branding

Legal requirement (brief §2): remove every `*-branding-openSUSE`
package or replace it with the `*-branding-basedonopensuse`
counterpart the Trademark Guidelines describe.

**Finding:** as of 2026-12-19 there are **no**
`*-branding-basedonopensuse` packages — and no `basedonopensuse`
provides — anywhere in the current Tumbleweed oss metadata (56
`*-branding-openSUSE` packages exist). The counterparts that do
exist are the `*-branding-upstream` packages. This tree therefore:

- names 15 `*-branding-upstream` packages explicitly in
  `teams/desktop.xml` (branding, gdm, grub2, plymouth, gtk2/3/4,
  gio, gnome-menus, libreoffice, MozillaFirefox, NetworkManager,
  PackageKit, systemd-default-settings, gfxboot), and
- ignores all 18 GNOME-relevant `*-branding-openSUSE` packages so
  the patterns cannot pull them back in.

Three have no `-upstream` counterpart and are ignored with no
replacement in this stage: `wallpaper-branding-openSUSE` (Access
OS's own branding package is the eventual answer),
`systemd-presets-branding-openSUSE` (open item: check at build time
what presets the image loses — most service presets also ship in
`systemd-presets-common-SUSE`, but that was not verified package by
package), and `hicolor-icon-theme-branding-openSUSE` (minor).

**OBS wiring update (2026-12-21):** OBS project
`home:Boo15mario:AccessOS` is live. Its first package,
`access-os-branding` 1.0-1.1 (noarch), built successfully for
openSUSE_Tumbleweed / x86_64 and the repository state is
`published`. `repositories/custom.xml` now carries the live
repository (alias `obs-boo15mario-access-os`, imageinclude=true)
and `teams/desktop.xml` enables `access-os-branding`; the other
commented OBS packages remain commented until each one builds.
The published repository root, `repodata/repomd.xml`, and
`repodata/repomd.xml.key` all answer HTTPS 200, and the primary
metadata names the `access-os-branding-1.0-1.1.noarch.rpm`.

Two limits of the current branding package were found while
wiring it in and are recorded rather than papered over:

- It does **not** yet replace `wallpaper-branding-openSUSE` in
  capability terms: its payload is the identity file, NOTICE and
  logos under `/usr/share/access-os-branding/`; it ships no
  wallpaper payload and no `wallpaper-branding` Provides. The
  *-branding-upstream set and all 18 *-branding-openSUSE ignores
  therefore stay exactly as they were, including the wallpaper
  ignore.
- os-release ownership — **decided 2026-12-21 (Alek): the
  package owns it.** From 1.1, `access-os-branding` installs
  os-release at `/usr/lib/os-release` — the path openSUSE's own
  *-release packages use (`/etc/os-release` symlinks to it) —
  and the duplicate reference copy under
  `/usr/share/access-os-branding/` is dropped: nothing consumed
  it, and a second copy is how the dual ownership arose. The
  os-release block in `config.sh` is removed (replaced by a
  comment pointing here), so the package is the single owner;
  the file's content is byte-identical to what config.sh wrote
  (md5 78b1bcad…). The change is **staged locally only** (spec +
  `access-os-branding-1.1.tar.gz` in `obs/access-os-branding/`,
  spec verified with a local rpmbuild: the RPM ships
  `/usr/lib/os-release` and no datadir copy) — **not yet
  uploaded to OBS**; the live package is still 1.0. The
  wallpaper payload designed for 1.1 (open item 7) joins this
  same version when its staging completes. One consequence
  flagged for first build: `openSUSE-release` also owns
  `/usr/lib/os-release` and stays in the image for its release
  plumbing, and two packages shipping the same path with
  different contents file-conflict — so the first build must
  settle how openSUSE-release's os-release is displaced (the
  config.sh overwrite used to mask this). Also recorded: the
  CLI installer's no-tree fallback (`customize.py`'s
  FALLBACK_OS_RELEASE) still embeds a copy of the identity for
  the standalone path — byte-identical to the package's file
  today, and in that mode the package is installed first, so
  the fallback write changes nothing; whether the fallback
  should stop writing os-release too is a follow-up decision,
  not made here.

The image name/description carry the sanctioned tag-line:
specification "Access OS — Based on openSUSE", ISO publisher
"Access OS", and the NOTICE file in config.sh states the
no-affiliation wording.

## config.sh — what ported, what didn't

Ported (distro-agnostic): machine-id clearing, grub defaults,
root lock, graphical default target, dconf profile + defaults,
os-release (rewritten for openSUSE: `ID_LIKE="opensuse suse"`,
tag-line in PRETTY_NAME; **the config.sh block was removed
2026-12-21 — the access-os-branding package owns
/usr/lib/os-release now, see §Branding**), NOTICE (rewritten to the openSUSE
Guidelines' terms), Getting Started (Orca section), Piper
speech-dispatcher wiring (identical config; **guarded** on the
voice payload existing, since the packages are OBS gaps), System76
detector script + unit (identical logic; script early-exits while
the System76 services are absent), Plymouth theme selection
(**guarded** on the theme directory existing).

Not ported: Waydroid enable + its Getting Started section (no
package), the /boot population guard and BLS normalization
(anaconda-defence; KIWI owns boot setup here), the anaconda
graphical-target post-script and /.buildstamp (anaconda-only),
SELinux booleans (openSUSE's default MAC is AppArmor), and all of
upstream Fedora's per-profile blocks for profiles this tree does
not have.

Build-time verification items in config.sh: the dconf theme values
(Breeze-Dark / breeze-dark / breeze_cursors) are Fedora's; the
Tumbleweed packages carrying them are named in teams/desktop.xml,
but the theme *names* inside those packages are only proven by a
boot test.

## Installer

**Decided and staged (2026-12-20, at Boo15mario's direction): a
custom CLI installer of Access OS's own**, in `installer/` —
not Agama. The Agama audit (§Installer history below) found
Agama's storage model fully sufficient but two blockers for this
edition: its live session never starts Orca (speech FAIL), and
the root/home picker question cannot be expressed in Agama's UI
without forking the web UI — the maintenance burden a switch was
meant to shed. The CLI installer answers both: plain-text
prompts only (screen-reader native by construction, no curses,
no timed defaults), and the two-question picker *is* its flow.

Design in brief (full detail: `installer/README-INSTALLER.md`):

- **Mode: zypper into a mounted target root.** This tree builds
  only a live ISO — no raw/OEM image exists for an apply-image
  mode to deploy — so the installer parses this tree's own KIWI
  XML (Desktop-Live closure: 11 repos, 83 packages, 19
  ignore/delete locks) and installs that set with
  `zypper --root`, then runs this tree's `config.sh` in a chroot
  so installed and live systems share one configuration source.
  Copied off-tree, it falls back to a bundled JSON snapshot of
  the same definition. An image-applying mode can slot behind
  the same step-list executor if the tree grows a disk type.
- **Storage semantics carried over from the Fedora edition
  unchanged**: XFS on LVM; `rootvg` on the system disk (root +
  swap); a pinned /home gets its own disk, its own `homevg`,
  and a real /etc/fstab entry; and the Dec 20 fix rule — a
  pinned /home is **refused loudly, never silently dropped**,
  when its disk is too small (minimums: system disk 12 GiB,
  home disk 2 GiB).
- **Snapshot pinning built in**: core repos are served from
  `download.opensuse.org/history/<snapshot>/` with the item-11
  floor (20261215) enforced; Packman/vendor repos are not
  snapshotted upstream and stay rolling. The update repo also
  stays rolling, from the GWDG mirror — the history tree's
  update/ is unusable (see the fix pass below).
- **Safety**: disks in use by the live system (the live disk
  itself included) are refused at plan time, by name, even when
  named on the command line; nothing destructive exists before
  the user types the target disk's name in full (and the home
  disk's name too, when pinned); `--dry-run` prints the plan and
  every command and runs nothing but `lsblk`.
- **Portability**: Python 3 stdlib only; runs from any live
  environment on arbitrary x86_64 hardware; `--disks-file` loads
  a fake machine for tests and forces dry-run.

Verification (2026-12-20): py_compile clean; 14 unit tests pass
(pinned layout, fstab, live-disk and too-small refusals,
snapshot floor, real-tree parse); dry-runs exercised on a fake
machine and on a real (BIOS) machine, including the standalone
bundled-snapshot fallback. `components/live.xml` is
unchanged: the installer is not yet part of the image (shipping
it — root overlay vs OBS package — is an open decision in the
installer README).

**First real install test (2026-12-20, hermes-boo VM):** the
installer ran in a Tumbleweed GNOME Live (snapshot 20261219)
guest, 40 GiB system disk + 30 GiB home disk, UEFI. It reached
step 43 of 44 — partitioning, LVM, snapshot-pinned repos, all
packages, fstab, config.sh and user creation all worked — and
stopped at the bootloader step. With that one step completed by
hand, the installed system booted from its own disk to GDM with
/home mounted from homevg. The test used a 4-line workaround
copy of the definition; the findings below are the fix pass
that landed those equivalents in this tree properly
(2026-12-21):

1. **Step 43 blocker (installer code).** The chroot setup
   bind-mounted /sys with a plain `mount --bind`, which does
   not propagate the efivarfs submount at
   /sys/firmware/efi/efivars — so shim-install's efibootmgr
   call failed ("EFI variables are not supported on this
   system"), no NVRAM entry was written, and grub2-mkconfig
   never ran. All four chroot binds (/dev, /proc, /sys, /run)
   are now `mount --rbind`, which carries every submount
   (efivars, /dev/pts, /dev/shm) along.
2. **Target directory (installer code).** The installer never
   created its --target directory, so the first mount failed
   on a fresh live environment ("mount point does not exist").
   A `mkdir -p` step now precedes the mount, and the failure
   message no longer claims the target "is left mounted" when
   the run may have stopped before any mount happened.
3. **Re-run over an existing install (installer code).**
   sgdisk --zap-all does not clear LVM signatures and old VGs
   stay active, so a second run over a previously installed
   disk failed at pvcreate. Each target disk now gets a
   cleanup step first (deactivate and remove every VG whose
   PVs sit on that disk, swapoff its partitions, wipefs the
   disk and its partitions), and each new PV is wipefs'd
   again after partitioning, before pvcreate.
4. **Update repository (tree data).** The snapshot-pinned
   update repo is broken upstream: the history tree has no
   update/ for 20261215 (404), and the 20261219 history update
   URL redirects https -> http, which zypper refuses. With its
   own default snapshot the installer could not refresh
   repositories at all. `tumbleweed-update` now points at the
   GWDG mirror (https://ftp.gwdg.de/pub/opensuse/update/tumbleweed/),
   unpinned/rolling like Packman — acceptable because the
   update repo is empty or carries only out-of-band fixes by
   design, and the mirror serves it over https.
5. **OpenH264 names (tree data).** `openh264` exists in the
   Cisco repo only as a source package; the binary is
   `libopenh264-8`, which the tree now names.
   `gstreamer-plugin-openh264` is dropped: the Cisco repo's
   build requires libopenh264.so.7, which it no longer ships
   for x86_64 (only .so.8; .so.7 is ppc64-only), so the plugin
   is uninstallable today. mozilla-openh264 still gives
   Firefox the codec and gstreamer-plugins-libav covers
   GStreamer H.264 decode; revisit if Cisco rebuilds the
   plugin against .so.8.
6. **wallpaper-branding lock (installer code + tree note).**
   The tree's `<ignore name="wallpaper-branding-openSUSE"/>`
   cannot be translated into a zypper lock: the package is
   the only provider of the `wallpaper-branding` capability,
   which the base pattern chain (patterns-base-basic_desktop
   -> icewm -> desktop-data-openSUSE) hard-requires, so the
   lock makes the whole install unsolvable. Trade-off: the
   ignore **stays in the tree** — it still expresses the
   branding intent and still governs a KIWI build, whose
   ignore semantics drop the requirement itself — but the
   installer's lock translation exempts this one name
   (`UNLOCKABLE_IGNORES` in kiwi.py) and lets the package in
   as a pattern dependency. Installed systems therefore carry
   the stock openSUSE wallpaper package until
   access-os-branding exists on OBS and provides
   `wallpaper-branding` itself; then the exemption can go.
   Definition counts after this pass: 82 packages, 19 locks.
   **Follow-up (2026-12-21, later the same day):** the
   exemption has gone — access-os-branding 1.1 was staged
   providing `wallpaper-branding = 84.87.20240405` with the
   wallpaper payload (open item 7), UNLOCKABLE_IGNORES is now
   empty, the bundled definition is regenerated (84 packages,
   21 locks) and the suite is still 25/25 with the two
   wallpaper tests flipped to assert the lock. The caveat
   recorded in kiwi.py applies: the lock is solvable only
   once 1.1 is published in the OBS repo.

   The re-test (below) found two more defects in the same
   area, also fixed in this pass:
7. **Final unmount left the target mounted (installer code).**
   The recursive bind of /run clones the live session's
   /run/user/<uid> mount into the target, and logind keeps
   that clone busy, so the closing `umount -R` failed with
   "target is busy"; the step being optional, the install
   reported success but left the whole target tree mounted —
   and the disks then looked "in use" to any later run. The
   step now falls back to `umount -R -l` (lazy detach).
8. **Mount propagation (installer code).** Live systems mount
   / as shared, so unmounting an rbind clone can propagate
   back and unmount the live system's own submounts — a
   manual recovery unmount during the re-test unmounted the
   guest's /dev/pts, /dev/shm and efivars. A
   `mount --make-rprivate <target>` step now runs immediately
   after the binds, keeping every later mount and unmount
   inside the target tree.

Unit tests after the fix pass: 25 pass (the original 14 plus
step-list tests for the cleanup/wipefs/mkdir ordering, the
--rbind binds, the rprivate step, the lazy-unmount fallback
and the corrected failure message, and tree-parse tests for
the OpenH264 names, the wallpaper exemption and the mirror
update repo).

**Re-test (2026-12-21, hermes-boo VM, fixed tree, no test-copy
workarounds):** fresh 40 GiB + 30 GiB disks, fresh OVMF vars,
Tumbleweed GNOME Live snapshot 20261219 as the install
environment, default snapshot 20261215. **Run 1 completed all
50 steps unattended, exit 0** (~32 min): efibootmgr showed
Boot0002 `access-secureboot` first in BootOrder, written by
the installer's own shim-install; grub.cfg generated; rootvg
(root XFS 33.72 GiB + swap 5.78 GiB) on the system disk and
homevg (home XFS 30 GiB) on the pinned disk; fstab correct;
2,241 RPMs including libopenh264-8 and — per the documented
exemption — wallpaper-branding-openSUSE. **Run 2, over the
disks run 1 had just installed onto (active rootvg/homevg,
nothing mounted), also completed all 50 steps, exit 0** —
the cleanup steps removed the old VGs and pvcreate
succeeded, proving the re-run path; afterwards nothing was
left mounted under the target and the live guest's /dev/pts
and efivars were intact (the rprivate step containing the
unmount, as designed), and efibootmgr showed the boot
entries rewritten for the new ESP. The VM was then booted
from the installed disks alone: the guest agent reported
**Access OS, kernel 7.3.8-1-default**, with / on vda2,
**/home xfs on vdb1** and /boot/efi on vda1, and a
screendump showed the **GDM login screen listing user
alek** (screenshot: hermes-boo ~/accessos-tw-test/logs/
boot-gdm-fix.png). The test VM and disks are left in place
on hermes-boo, shut down.

OBS wiring follow-through (2026-12-21): adding the OBS
repository and access-os-branding changed the tree definition,
so the installer's bundled snapshot was regenerated with
`installer/tools/dump_data.py` (now 11 repos, 83 packages, 19
locks, 1 delete). The installer test suite then passed in full:
25 tests.

Historical note: the pre-decision text of this section read
"Open — deliberately not built in this stage", pending the
Agama audit. The audit's ADOPT list still stands as design
input (its live plan-preview idea is this installer's
print-the-whole-plan-and-command-list step).

**No-LVM layout (2026-12-23, Boo15mario's direction):** the
storage semantics above are superseded for new installs. The
installer no longer builds LVM: the system disk gets a boot
partition (512 MiB ESP or 8 MiB BIOS boot), a swap partition
(RAM size clamped to 2–8 GiB) and an XFS root partition with
the rest of the disk; a second disk selected for /home gets
one whole-disk XFS partition; single-disk installs keep /home
inside /. The pinned-/home loud-refusal rule, the snapshot
floor and the typed disk-name confirmation are unchanged, and
the first step on each target disk still removes old VGs, so
re-running over a pre-change LVM install works. Commits
be88d36 (layout + tests + README) and ca43596 (wheel-group
fix the re-proof exposed: current Tumbleweed creates `wheel`
only via the system-group-wheel package, which is not in the
package set, so the chroot customize script now creates the
group when absent). 29 unit tests pass. VM re-proof on
hermes-boo (Tumbleweed Live snapshot 20261219, UEFI, tree at
ffbfa94): two-disk (40 + 30 GiB) and single-disk (40 GiB)
installs both completed all 42 steps unattended, exit 0;
lsblk/blkid/fstab confirm the plain-partition layout with no
LVM anywhere (`pvs`/`vgs`/`lvs` empty, /dev/mapper holds only
`control`), and both installed systems booted from their own
disks to the GDM greeter (guest-agent fsinfo: two-disk
/ = XFS on /dev/vda3, /home = XFS on /dev/vdb1; single-disk
/ = XFS on /dev/vda3, no /home mount). One earlier attempt
aborted at the package step while the OBS repo was
mid-republish (firmware-manager-notify missing from the
medium); re-run against the settled repo passed. Full
record: installer/README-INSTALLER.md §Verification.

## Validation

- `config.sh`: `bash -n` clean.
- Re-validated 2026-12-21 after the os-release ownership
  change (§Branding): `bash -n` clean on config.sh, and the
  before/after diff is exactly the one removed os-release
  block (now a comment); KIWI loader re-run clean (8 profiles,
  Desktop-Live iso state constructs, 11 repository sections,
  83 unique Desktop-Live package names including
  access-os-branding); the installer's bundled
  image-definition.json verified byte-equivalent to a fresh
  regeneration from the tree (no regeneration needed — the
  package set did not change) with access-os-branding a hard
  member of the install set, and the installer unit tests pass
  25/25.
- Re-validated 2026-12-21 after the distribution-release
  staging (open item 7, route (a)): KIWI loader re-run clean
  (8 profiles, Desktop-Live iso state constructs, 11 repository
  sections, 85 unique package entries including the newly named
  openSUSE-repos-Tumbleweed, 20 ignores including the new
  openSUSE-release ignore); installer definition regenerated
  (84 packages, 20 locks — openSUSE-release locked, deliberately
  not exempted) with unit tests 25/25; local rpmbuild of the
  access-os-branding 1.1 spec succeeds and the built RPM's
  provides/conflicts/file list were compared against the real
  openSUSE-release and Aeon-release RPMs (see open item 7 for
  the full record and the execution-risk flag note).
- KIWI description: loaded with KIWI 11.1.19 (the Fedora build
  tools venv, `~/workspace/fedora-custom-image/build-tools/venv`) —
  the same KIWI the Fedora builds use, invoked the same way
  (its `XMLDescription` loader schema-validates on load and applies
  the schemaversion transform, 7.4 → 8.5, exactly as it does for
  the Fedora file). Result after the 2026-12-21 OBS wiring:
  parses clean — 8 profiles with the expected requires chains
  (Desktop-Live → GNOME-Desktop + LiveInstall), 84 package
  entries across 11 sections, 18 branding ignores, 11
  repositories, iso build type present. The loader resolves the
  new `obs-boo15mario-access-os` repository to the published OBS
  URL and finds `access-os-branding` in the Desktop-Live image
  package section. (Package count 84 -> 83 in the 2026-12-21
  installer fix pass — gstreamer-plugin-openh264 dropped,
  openh264 renamed to libopenh264-8 — then 83 -> 84 when
  access-os-branding was enabled; see §Installer and §Branding.)
- Every package name in the tree was verified present in the
  metadata listed in §Verification method (the four OpenH264-repo
  and libdvdcss-repo names against their own repos' metadata; the
  rest against oss/non-oss/Packman).
- **No image build was attempted** (per this stage's scope), so
  nothing here proves the solver can satisfy the full set, that
  the branding ignores hold against every pattern requirement, or
  that the image boots.

## Open items

1. **OBS project — live; seven of seven own packages publish.**
   Project `home:Boo15mario:AccessOS` exists, its repository is
   wired into this tree, and access-os-branding is built and
   enabled. As of 2026-12-22, access-os-plymouth-theme,
   piper-voice-en-us, blindpilot, muse-cli,
   access-os-arcade-config and codex-cli also build and
   publish, and piper-tts 1.4.2-4 — the last holdout — built
   and published the same day: its %files now uses rpm's
   %{_libdir} plus a Python-version glob instead of the
   interpreter-queried platlib (which resolved to a
   /usr/local-prefixed path in the OBS build environment),
   matching where pip actually installs on Tumbleweed. All
   seven are enabled: the six Desktop ones in
   teams/desktop.xml (access-os-arcade-config's image entry
   belongs to the future Arcade profile — item 6). (Waydroid
   and the System76 set are separate later phases — items 3
   and 4.)
2. **Piper TTS** packaging for Tumbleweed (upstream piper1-gpl;
   Fedora's python3-piper-tts spec is the starting point) — until
   then Orca falls back to espeak-ng, which is in the image.
3. **Waydroid** — **packaged and staged 2026-12-22** (OBS upload
   still to do): waydroid 1.6.3 plus the binder chain it needs —
   libglibutil 1.0.83, libgbinder 1.1.57, python3-gbinder 1.1.1 —
   all four staged in Boo15mario/access-os-obs with packaging
   records, none of them in Tumbleweed (re-verified 2026-12-22
   against openSUSE:Factory and the oss binary metadata;
   everything else waydroid needs — lxc, python314-gobject,
   python314-dbus-python, typelib-1_0-Gtk-3_0, polkit,
   iptables — is in Tumbleweed). Remaining: the signed-in OBS
   upload, the first builds (build order libglibutil ->
   libgbinder -> python3-gbinder -> waydroid), then
   uncommenting waydroid in teams/desktop.xml. Two standing
   caveats, recorded in the waydroid package README: (a) the
   Android system/vendor images are NOT packaged — `waydroid
   init` downloads them on first run, which is this edition's
   first-run step for the feature; (b) the stock Tumbleweed
   kernel-default does not build the Android binder driver
   (CONFIG_ANDROID unset, no CONFIG_ANDROID_BINDER_IPC in the
   x86_64 default config — checked 2026-12-22 in
   openSUSE/kernel-source), so the container cannot start on
   the stock kernel; a binder-capable kernel is the user's to
   provide, and solving that in the image is a separate
   decision, not part of the packaging.
4. **System76 set** — **all six packaged and staged 2026-12-22**
   (OBS upload still to do): system76-driver 24.04.23,
   system76-power 1.2.8, system76-firmware 1.0.79 (plus its
   daemon subpackage), firmware-manager 0.1.5,
   system76-acpi-dkms 1.0.2, system76-io-dkms 1.0.4, staged in
   Boo15mario/access-os-obs with packaging records; none exists
   in Tumbleweed (re-verified 2026-12-22 as in item 3). The
   KMP-vs-dkms decision went to **DKMS** for both kernel
   modules: upstream's own packaging is DKMS (both repos ship
   the dkms.conf templates the packages install), the Fedora
   COPR set this mirrors is DKMS, and a KMP would need a
   rebuild for every Tumbleweed kernel — the reasoning and the
   Secure Boot caveat are recorded in the system76-acpi-dkms
   package README. The three Rust packages (system76-power,
   system76-firmware, firmware-manager) vendor their crates
   via an OBS cargo_vendor _service, with locally generated
   vendor tarballs (sha256 in the package READMEs) as the
   fallback. Remaining: the signed-in OBS upload, the first
   builds, then uncommenting the six in teams/desktop.xml —
   the config.sh DMI detector is already staged and guarded,
   and goes live on its own once the packages land.
5. **Installer** — decided 2026-12-20: custom CLI installer,
   staged in `installer/` (§Installer). Remaining: first real
   install in a VM, then shipping it on the ISO (root overlay
   vs OBS package).
6. **Arcade profile** — packages mapped (§Mapping); add the
   profile + the install-time choice equivalent when this edition
   gets an installer story.
7. **Branding leftovers** — hicolor-icon-theme-branding-openSUSE
   still has no replacement yet. wallpaper-branding-openSUSE's
   replacement is staged in access-os-branding 1.1 (wallpaper
   payload + exact-EQ Provides; see the wallpaper update
   below) but not yet uploaded, so the live image still
   carries the stock package until the 1.1 upload lands. The
   systemd-presets-branding-openSUSE preset-loss check at first
   build is also still open. **Closed 2026-12-21: the
   os-release single-owner decision** — Alek decided the
   branding package owns os-release; the change is staged
   locally (spec/tarball 1.1, config.sh block removed; see
   §Branding) and awaits the OBS upload, which rides along
   with this item's wallpaper payload in the same 1.1.
   **Wallpaper update (2026-12-21, STAGED into 1.1; license
   settled):** the requirement is verified
   against live Tumbleweed oss metadata: desktop-data-openSUSE
   (15.2.20200107-3.3) has the only versioned require,
   `wallpaper-branding = 84.87.20240405` (exact); five other
   packages (cockpit-ws, fvwm2, libgarcon-,
   lightdm-gtk-greeter- and xfdesktop-branding-openSUSE)
   require it unversioned. A versioned Provides at exactly
   84.87.20240405 satisfies all of them; an unversioned or
   differently-versioned one does not satisfy the EQ require.
   wallpaper-branding-openSUSE (84.87.20240405-5.8) itself
   carries `Provides: wallpaper-branding = 84.87.20240405`
   plus `Conflicts: wallpaper-branding` — the family pattern
   (plymouth-branding-openSUSE does the same) that the
   access-os-branding update mirrors. Its payload layout,
   mirrored under Access OS names (the real RPM's file list
   was read directly): a Plasma wallpaper
   package dir /usr/share/wallpapers/<Name>default/
   (metadata.json, screenshot.png, contents/images/
   default.png + default-dark.png + a resolution-named
   symlink), /usr/share/wallpapers/default.png symlink chain,
   and a /usr/share/gnome-background-properties/*.xml entry.
   Artwork source (Alek's direction): GitHub repo
   access-os-artwork ("Official branding, wallpapers, and
   icons for access-OS") holds exactly one wallpaper,
   assets/wallpaper-dark.png (dark variant only; its
   default.nix installs it under share/backgrounds/access-os/
   with a generated GNOME properties XML). The older
   access-os-wallpaper repo holds
   11 JPEGs (0001–0011.jpg, no license or provenance info)
   and was not chosen.
   **License settled 2026-12-21 (Alek): MIT.** The artwork
   repo's default.nix declares MIT in meta; that declaration
   wins over the CC0-1.0 the OBS spec carried. The spec's
   single License field is now MIT and the tarball LICENSE
   carries the MIT text.
   **Staged 2026-12-21** (Alek confirmed processing the
   hermes-boo clones): wallpaper-dark.png was retrieved from
   the clone at ~/artwork-inventory/ on hermes-boo and
   verified — real PNG, 1920x1080, 16-bit RGB, 38,966 bytes,
   sha256 abff03052cb16e65ec24e7f29529ded95121f4b7408eca177
   775695999a48a4d; a pristine copy sits in the staged tree
   at obs/access-os-branding/artwork-source/ and inside the
   1.1 tarball as wallpapers/wallpaper-dark.png. The spec
   gained `Provides: wallpaper-branding = 84.87.20240405` +
   `Conflicts: wallpaper-branding` and the mirrored payload:
   GNOME /usr/share/backgrounds/access-os/wallpaper-dark.png
   + gnome-background-properties/access-os.xml ("access-OS
   Dark"; the dark image fills both the <filename> and
   <filename-dark> slots for now), Plasma
   /usr/share/wallpapers/AccessOSdefault/ (metadata.json,
   screenshot.png, contents/images/default.png +
   default-dark.png + 1920x1080.png -> default.png), and the
   chain /usr/share/wallpapers/default.png -> AccessOS.png ->
   AccessOSdefault/contents/images/default.png plus the
   Hidden default.png.desktop (openSUSE's SLEdefault symlink
   deliberately not mirrored — a SUSE product-line name).
   Local rpmbuild of the updated 1.1 spec is green; the built
   RPM's file list and Provides/Conflicts carry the payload
   and the exact-EQ provide, its License reads MIT, and every
   installed image copy cmp-matches the repo source
   byte-for-byte.
   **Installer follow-through done 2026-12-21:**
   wallpaper-branding-openSUSE is removed from
   UNLOCKABLE_IGNORES in installer/access_os_installer/kiwi.py
   (the set is now empty; the comment there records the
   history and the caveat that the wallpaper lock is only
   solvable once 1.1 is published), the bundled
   data/image-definition.json is regenerated (11 repos, 84
   packages, 21 locks, 1 delete), the two tests that encoded
   the old exemption now assert the lock, and the suite is
   25/25. The KIWI <ignore> in teams/desktop.xml stays — it
   is the trademark-exclusion mechanism, not the blocker.
   **Generated wallpapers staged 2026-12-21 — 1.1 content
   complete:** the four wallpapers Alek approved (generated
   for Access OS at his direction; MIT like the rest of the
   artwork; PNG conversions of the generated WebPs live in
   obs/access-os-branding/artwork-source/ next to the dark
   original, the WebPs stay in artwork-generated/) joined
   the payload. wallpaper-light.png (the dark original's
   light twin, off-white/black ring/red disc) takes over the
   light slots as designed: the GNOME XML's default entry —
   renamed "access-OS" — pairs it as <filename> with
   wallpaper-dark.png as <filename-dark>, and Plasma
   AccessOSdefault's contents/images/default.png is now the
   light twin with default-dark.png staying the dark
   original (screenshot.png stays the dark image). Three
   more designs are additional backgrounds under
   /usr/share/backgrounds/access-os/ with their own XML
   entries: "Access OS Sound Rings" (dark, concentric rings
   around the emblem), "Access OS Braille Dots" (dark, dot
   field with the emblem right of center — revised at
   Alek's direction so the dots spell "Access OS" in real
   Braille; the shipped PNG is that revision, sha256
   e772b2308fb40a279280d65616308aee599eaa68c35185e865c
   027a90fa49e5a) and "Access OS Waveform" (light, black
   wave through the emblem); single-variant entries carry
   the same file in both XML slots. Local rpmbuild of the
   final 1.1 spec is green (only the pre-existing deliberate
   %% provide warnings), the built RPM's header shows
   License MIT + wallpaper-branding = 84.87.20240405
   provide / wallpaper-branding conflict, all five
   installed wallpapers cmp-match artwork-source/
   byte-for-byte, the rest of the 1.1 payload is intact,
   and the installer unit tests are 25/25. The upload
   bundle is prepared at obs/access-os-branding/upload/
   (access-os-branding.spec +
   access-os-branding-1.1.tar.gz + UPLOAD-NOTE.md):
   uploading replaces the 1.0 spec and removes the 1.0
   tarball in home:Boo15mario:AccessOS/access-os-branding.
   **Immediate next step: that single 1.1 upload to OBS**
   (via the signed-in browser session). Nothing has been
   uploaded yet.
   **Follow-up (2026-12-21): the 1.1 upload landed, but
   the OBS build FAILED** — not in compilation: the RPM
   itself built, then SUSE's post-build filelist check
   rejected it with "access-os-branding-1.1-3.1.noarch.rpm:
   directories not owned by a package: /etc/zypp,
   /etc/zypp/vendors.d, /usr/share/backgrounds,
   /usr/share/gnome-background-properties,
   /usr/share/wallpapers". Cause: the spec installed files
   into those five system directories without owning the
   directories themselves, and the local rpmbuild used for
   every earlier verification does not run that check, so
   the gap was invisible locally. Fix (spec-only): %dir
   entries added to %files for exactly those five
   directories — %dir %{_sysconfdir}/zypp, %dir
   %{_sysconfdir}/zypp/vendors.d, %dir
   %{_datadir}/backgrounds, %dir
   %{_datadir}/gnome-background-properties and %dir
   %{_datadir}/wallpapers — alongside the subdirectory
   %dir entries already present; a changelog bullet in the
   1.1 entry records it. Local verification: rpmbuild
   green (only the pre-existing deliberate %% warnings);
   the rebuilt RPM lists all five directories with
   directory modes, and its full payload diff against the
   pre-fix RPM is exactly those five added lines — nothing
   else changed. rpmlint (the tool carrying the SUSE
   checks) is not installed in this environment, so the
   %dir inspection stands in for it. The source tarball is
   untouched (sha256
   272e06b5031288fad45f622f1cf77b7c411b1c85fdbef0fd955e0d
   53f1f32604, identical in the staging dir and upload/).
   The fixed spec is refreshed into
   obs/access-os-branding/upload/. **Immediate next step:
   re-upload the fixed access-os-branding.spec to OBS
   (spec only — the 1.1 tarball already on OBS is the
   right one) and watch the build.**
   **openSUSE-release displacement (2026-12-21, verified against
   live Tumbleweed oss metadata via the GWDG mirror):**
   openSUSE-release 20261219 owns /usr/lib/os-release and
   /etc/os-release, provides `distribution-release` (plus
   product()/suse-release capabilities), conflicts
   `distribution-release`, and requires only
   `product_flavor(openSUSE)`. The only packages in oss requiring
   `distribution-release` are aaa_base, the kernel flavours,
   patterns-base-minimal_base (and Aeon/Kalpa patterns),
   rpmdevtools, supermin and tela — all unversioned, so any
   provider satisfies them. Aeon-release/Kalpa-release/
   MicroOS-release are the upstream model for a derivative:
   each provides `distribution-release`, conflicts it, and ships
   /usr/lib/os-release, /etc/os-release and its own
   /etc/products.d/<Name>.prod. Two staging routes follow, not
   yet chosen: (a) access-os-branding itself provides/conflicts
   `distribution-release` and ships AccessOS.prod +
   baseproduct symlink + /etc/os-release symlink (one package,
   matches Alek's "branding package owns os-release" decision);
   or (b) a separate access-os-release package on the Aeon
   model, with branding keeping only assets. Either route also
   needs: openSUSE-release on the KIWI ignore list (and the
   installer's lock translation checked against it, the
   wallpaper-branding lesson), openSUSE-repos-Tumbleweed named
   explicitly if the pattern chain only pulled it via the
   release package (it is a separate package — repo plumbing
   does not have to go with openSUSE-release), and a decision
   on the /etc/YaST2/control.xml + vendors.d files
   openSUSE-release also ships. Until one route is staged and
   built, branding 1.1 must not be uploaded as-is into an image
   that also contains openSUSE-release: the two file-conflict
   on /usr/lib/os-release.
   **Route (a) staged 2026-12-21 (Alek's choice):**
   access-os-branding 1.1 is now the distribution-release
   replacement, staged locally only — the live OBS package is
   still 1.0, and 1.1 must not be built into an image until it
   is the uploaded build. Verified against the real
   openSUSE-release and Aeon-release 20261219-4464.1 RPMs
   (file lists, headers, payloads read as text): the spec
   carries the models' unversioned `Provides:
   distribution-release` and `Conflicts: distribution-release`,
   the product-identity provides their .prod files generate
   (product() = AccessOS, product(AccessOS) = 0.1-0,
   product-cpeid(), product-endoflife(), product-label(),
   product-update() = dup, product-url(releasenotes),
   system-installation() = AccessOS, suse-release and
   suse-release-oss versioned to the package), and
   `Requires: coreutils` for its scriptlet. It ships
   /usr/lib/os-release, the /etc/os-release symlink
   (../usr/lib/os-release, as both models ship it),
   /etc/products.d/AccessOS.prod (new, modeled on Aeon.prod),
   and claims /etc/products.d/baseproduct from %post only if
   unclaimed — Aeon-release's pattern, not openSUSE-release's
   shipped symlink. Deliberately not mirrored: a
   product_flavor(AccessOS) self-require (theirs is generated
   by the product builder; nothing provides ours, so it would
   make the package uninstallable) and Aeon's kernel < 4.4
   conflict (an Aeon-specific guard). Two recorded deviations
   in AccessOS.prod: <vendor> is "Access OS", not "openSUSE"
   (Aeon is an openSUSE project product; Access OS is
   independent — the cpeid follows the vendor,
   cpe:/o:access_os:accessos:0.1), and <version> is the
   Access OS image version 0.1 (AccessOS.kiwi placeholder,
   open item 9), not a snapshot date — the field moves with
   the image version when item 9 is settled. Tree side:
   openSUSE-release is now on the KIWI ignore list in
   teams/desktop.xml, and the installer's lock translation
   locks it too — safe, unlike the wallpaper case, because
   access-os-branding is in the install set and provides the
   capability (metadata scan of all 52,968 oss packages:
   nothing requires openSUSE-release by name; every
   distribution-release requirement — aaa_base, kernels,
   patterns-base-minimal_base, patterns-aeon/kalpa/tik-base,
   rpmdevtools, supermin, tela — is unversioned; nothing
   requires product(), product(openSUSE), aaa_version or
   system-installation()). openSUSE-repos-Tumbleweed is now
   named explicitly in teams/desktop.xml: nothing in oss
   requires it into this set and only the not-included
   patterns-media-rest_dvd recommends it, so the repo
   plumbing would otherwise have been lost with the release
   package. The stale core.xml comment claiming repo signing
   keys come from openSUSE-release was corrected — the
   current RPM ships no key files; keys come from repo
   metadata. Local verification: rpmbuild of the 1.1 spec
   succeeds and the built RPM's provides/conflicts/file list
   match the model forms (including the single-% URL-encoded
   product-cpeid()/product-url() values); the %post link
   logic was simulated and is idempotent; the installer
   definition was regenerated (84 packages, 20 locks) and
   its 25 unit tests pass; the KIWI loader re-validates the
   tree (8 profiles, 85 unique package entries, 20 ignores,
   11 repositories). Still open for the first build to
   prove, or to decide before it: the solver actually
   picking access-os-branding for distribution-release in
   both the KIWI and installer paths, baseproduct present
   and zypper reporting the AccessOS product after install,
   and the parts of openSUSE-release's payload Access OS
   does not replace — /etc/YaST2/control.xml,
   /etc/issue.net, /usr/lib/issue.d/* and
   /usr/lib/motd.d/welcome (the YaST control file may be
   moot under the CLI installer). The vendors.d part of
   that inventory is settled — see the vendors.d decision
   below — and the banner/motd files plus control.xml are
   worked through in the payload-inventory paragraph after
   it. Note: the model RPMs
   and the locally built verification RPM were flagged by
   an automated execution-risk check during this pass; they
   were only read/queried in /tmp and a throwaway chroot,
   never installed anywhere, and no bytes from them are in
   the staged tree (AccessOS.prod and the spec text were
   authored locally, modeled on the .prod structure read
   as text).
   **vendors.d decision (2026-12-21, Alek: Access OS
   carries its own):** staged in the same local 1.1 —
   access-os-branding now ships
   /etc/zypp/vendors.d/00-AccessOS.conf (payload in the
   tarball as vendors.d/00-AccessOS.conf; spec %install
   and %files extended, everything else in 1.1 unchanged;
   nothing uploaded to OBS). Facts verified this pass:
   openSUSE-release's 00-openSUSE.conf (read as text from
   the 20261219 RPM) is a [main] group,
   "openSUSE,obs://build.opensuse.org/openSUSE:Factory,
   SUSE,SUSE LLC <https://www.suse.com/>"; the published
   access-os-branding 1.0 repo metadata shows OBS stamps
   this project's packages with Vendor
   "obs://build.opensuse.org/home:Boo15mario" (the home
   project, not the :AccessOS subproject path); the Cisco
   openh264 repo's packages carry only "openSUSE" and the
   Factory OBS string; Packman Essentials carries
   "http://packman.links2linux.de" (1602 of 1606 packages)
   and "Packman" (rpmkey-packman). The staged file's
   [main] group mirrors openSUSE's and adds the
   home:Boo15mario OBS string, so Access OS and openSUSE
   packages form one vendor family; Cisco needs no entry
   (both its strings are already in [main]). Packman is
   deliberately a separate [packman] group uniting its
   two strings, NOT merged into [main]: Packman builds
   stay sticky among themselves, and switching a package
   between openSUSE and Packman remains an explicit,
   solver-visible vendor change rather than a silent flip
   on a plain dup — the posture upstream Packman
   documents; the tree's repo priority 90 already
   expresses preference. No file-level conflict is
   possible on the vendors.d path: the filename differs
   from openSUSE-release's (00-AccessOS.conf vs
   00-openSUSE.conf), and Conflicts: distribution-release
   independently prevents co-installation. Local
   verification: rpmbuild of the updated 1.1 spec succeeds
   and the built RPM's file list includes
   /etc/zypp/vendors.d/00-AccessOS.conf with the designed
   content; syntax follows the model file's format
   exactly. Still undecided from the openSUSE-release
   payload inventory: /etc/YaST2/control.xml,
   /etc/issue.net, /usr/lib/issue.d/* and
   /usr/lib/motd.d/welcome.
   **Payload inventory worked through (2026-12-21, at
   Alek's direction):** the four remaining files were read
   as text from the openSUSE-release 20261219 RPM and the
   derivative precedent was checked against the real
   Aeon-release, Kalpa-release and MicroOS-release RPMs.
   Aeon ships none of the four; Kalpa and MicroOS ship
   exactly the /usr/lib/issue.d trio (renamed *-OS.issue)
   and neither issue.net, nor motd.d/welcome, nor
   control.xml. Settled and staged into the same local
   1.1 (spec + tarball; nothing uploaded):
   /usr/lib/issue.d/10-AccessOS.issue — the agetty console
   banner (agetty concatenates /usr/lib/issue.d/*.issue),
   shaped like Kalpa's 10-OS.issue: blank line,
   "Welcome to Access OS (Tumbleweed) - Kernel \r (\l).",
   blank line, with the agetty escapes \r (kernel release)
   and \l (tty) verbatim from openSUSE's
   10-openSUSE.issue; /usr/lib/issue.d/70-network.issue —
   byte-identical to openSUSE's and Kalpa's (verified with
   cmp): it is purely functional, the \a escape that
   expands to all IP addresses, carries no branding, and
   sits at the same path in every release package (the
   Conflicts: distribution-release keeps the copies
   apart); /usr/lib/issue.d/90-AccessOS.issue —
   byte-identical spacing (two blank lines) under the
   Access OS name, like Kalpa's 90-OS.issue;
   /etc/issue.net — the sshd network-login banner (shown
   only when an admin sets "Banner /etc/issue.net"):
   openSUSE's line carries the snapshot number its
   product builder bakes in, which a static package
   cannot, so the staged line reads "Welcome to Access
   OS (Tumbleweed) - Kernel %r (%t)." with sshd's %r/%t
   escapes kept; /usr/lib/motd.d/welcome — pam_motd's
   login message: "Welcome to Access OS - Based on
   openSUSE." plus the traditional "Have a lot of fun..."
   line. Verification: rpmbuild of the updated 1.1 spec
   succeeds (only the pre-existing deliberate %% warnings
   on the product provides); the built RPM's file list
   contains all five new paths plus %dir
   /usr/lib/issue.d (mirroring both models), and each
   built file cmp-matches the staged source; the rest of
   the 1.1 payload is intact. Nothing installer-side
   changed (same package, new files only), so the
   installer definition and tests were not re-run.
   **control.xml — analyzed, NOT staged; DECIDED by
   Alek Dec 21, 2026: omit it entirely.** The file (1,283
   lines) is the YaST *installation* control file: globals
   carrying workflow defaults (firewall on, autologin on,
   preferred_bootloader systemd-boot, SUSE registration
   toggles), the openSUSE online-repository definitions,
   system roles (KDE/GNOME/Xfce/Server), and the proposal
   and workflow module lists the YaST installer runs. Its
   consumers are the YaST installer and YaST's
   ProductControl library, which installed-system YaST
   modules consult for feature defaults — all with
   built-in fallbacks when the file is absent. No Access
   OS path consumes it: the KIWI build does not read the
   target's control.xml, the custom CLI installer never
   invokes YaST, and Agama (audited and not adopted for
   this edition) uses its own product definitions, not
   YaST control files. A metadata scan of all oss
   packages finds /etc/YaST2/control.xml mentioned only
   in openSUSE-release's own file list — nothing requires
   it by name or path. The derivative precedent is
   unanimous: Aeon, Kalpa and MicroOS all ship no
   control.xml. Shipping Tumbleweed's verbatim would be
   actively wrong for Access OS (its systemd-boot
   preference contradicts this tree's grub2+shim design,
   and its online repos and registration globals are
   openSUSE's installation policy, not branding), and an
   adapted copy would mean maintaining a 1,283-line
   control file for an installer Access OS does not use.
   Recommendation: omit; revisit only if a YaST-based
   installation path is ever adopted. With that, the
   openSUSE-release payload inventory is fully worked
   through: everything is either replaced in 1.1
   (os-release, products.d, vendors.d, issue.net,
   issue.d, motd.d) or, for control.xml, omitted by
   Alek's Dec 21, 2026 decision.
8. **basedonopensuse discrepancy** — the Trademark Guidelines
   describe *-branding-basedonopensuse packages that current
   Tumbleweed metadata does not contain; worth a question to the
   openSUSE side (or a re-check against Leap repos) before
   publishing, since the brief's must-do list assumes them.
9. **Image versioning scheme** for a rolling base (currently the
   `0.1` placeholder).
10. **First build** — solver satisfaction, branding-ignore
    behaviour against pattern hard-requires, dconf theme names,
    and a boot test all remain unproven until a build runs.
11. **Base snapshot floor: 20261215 or later** (Alek, Dec 20,
    2026, from the Tumbleweed week-51 review): snapshots before
    20261215 carry the CUPS 2.4.21 regression that printed
    completely black pages on many printers; 20261215 reverted
    the offending CUPS code. When the first build runs, pin the
    KIWI repository URLs to a snapshot repo at or after 20261215
    (download.opensuse.org/history/) instead of the rolling
    repos, and record the exact snapshot used in the build
    output. This also answers the versioning question in item 9
    for the first builds: the image version should name the
    base snapshot.
