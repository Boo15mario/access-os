# Boo15mario's custom Fedora image — customizations

Base: Fedora Workstation (GNOME) KIWI description from fedora-kiwi-descriptions
(pagure snapshot, May 2026; repositories use $releasever, so Fedora 45 is
selected at build time). Profiles: Workstation-Live and Workstation-Disk.
Upstream reference copy: ../kiwi/ — this folder (boo15mario-fedora/) is Boo15mario's copy.

Decided by Boo15mario, 2026-11-22: build with the KIWI description (not kickstart —
Fedora retired its kickstarts in December 2025).

## Custom repositories (repositories/custom.xml, included from Fedora.kiwi)
All set imageinclude="true" so they stay on the installed system:
- RPM Fusion free — download1.rpmfusion.org/free/fedora
- RPM Fusion nonfree — download1.rpmfusion.org/nonfree/fedora
- System76 COPR — szydell/system76 (download.copr.fedorainfracloud.org)
- Claude Code (Anthropic's official dnf repo) — downloads.claude.ai/claude-code/rpm/stable
- Tailscale — pkgs.tailscale.com/stable/fedora
- Google Chrome — dl.google.com/linux/chrome/rpm/stable

Repo signing keys are referenced in custom.xml; they get verified at first build.

## Packages to remove (teams/workstation.xml, type="delete")
- pipewire-config-raop — the PipeWire RAOP/AirPlay discovery package
  (Boo15mario, 2026-11-23: "pipewire raop packages")

## Packages to add (teams/workstation.xml, type="image") — Boo15mario, 2026-11-23
- claude-code
- google-chrome-stable
- tailscale
- virt-manager, with libvirt and the full QEMU set: qemu (Fedora's metapackage
  for all system and user emulators), qemu-kvm, qemu-img, qemu-tools,
  qemu-guest-agent

## Build record

First build completed 2026-11-23 on Kate's VM, inside a Fedora 45 build-host
rootfs (real dnf5/KIWI 11.1.16 on both sides of the chroot). Runner scripts:
../run-build-in-buildhost.sh, ../resume-build.sh, ../create-only.sh.
Result: ../build-output-build/Fedora.x86_64-45.iso (3.4 GB,
sha256 06a0508aff27e37d8b39388eaae4d3f9c26e7001aeb1b89646d816beafa4c3af).
Verified in the image: claude-code 2.1.323, google-chrome-stable 158,
tailscale 1.104.7, virt-manager 5.1.0, qemu-kvm 11.1.3, libvirt 12.6.0 all
installed; pipewire-config-raop absent.

Build-environment adaptations (NOT part of the image design; needed only
because this sandbox intercepts TLS and its kernel has no SELinux):
- Description preferences set to version/release-version 45, packagemanager
  dnf5; repositories/core.xml points at core-nonrawhide.xml.
- RPM Fusion signing keys referenced as file:// URLs (the download1 key
  URLs 404); Tailscale repo base URL has no $releasever segment.
- The sandbox egress-proxy CA was planted into the image during the install
  phase via KIWI's --ca-cert, then removed and the trust bundle regenerated
  before packing — the shipped ISO's CA store is stock (verified: no extra
  anchors).
- KIWI's SELinux relabel step was skipped (host kernel cannot set SELinux
  contexts), config.sh's setsebool call was shimmed on the resume pass, and
  the image's /etc/selinux/config is set to SELINUX=permissive so the live
  session and install run cleanly without file labels. On an installed
  system, switching back to enforcing triggers a full relabel on next boot.
- The live root filesystem packed into the ISO is EROFS (KIWI 11 default),
  in LiveOS/squashfs.img as usual.

## Known defect in the Nov 23 build — FIX BEFORE REBUILDING (found 2026-11-29)

The Nov 23 ISO's dbus-broker failure is root-caused: the build ran under umask 0007, so build-created files/dirs came out group-only — /etc and /var are 770 (stock 755) and /etc/machine-id is 660 (stock 444). dbus-broker's launcher child drops to the dbus user, cannot read /etc/machine-id (launcher.c +344, sd_id128_get_machine), and dies; GDM/polkit fail with it. Proven live under KVM: chmod 755 /etc /var plus chmod 444 /etc/machine-id in a live session makes dbus-broker, polkit and GDM all start. Full write-up: ~/workspace/your_files/fedora-45-dbus-broker-root-cause.md.

Fix for the next build:
1. Set `umask 022` explicitly in the runner scripts (run-build-in-buildhost.sh / resume-build.sh / create-only.sh) before any kiwi-ng step.
2. After `system prepare`, normalize modes in the image tree: chmod 755 on etc and var; chmod 444 on etc/machine-id after it is generated.
3. Add a pre-pack check: fail the build if a top-level dir lacks o+rx or etc/machine-id lacks o+r.

## Access OS layer (added 2026-11-29)

- Packages (teams/workstation.xml): breeze-gtk (Breeze + Breeze-Dark GTK
  themes), breeze-icon-theme (breeze + breeze-dark icons, breeze_cursors),
  plasma-breeze (Breeze style for Qt apps), orca (screen reader).
- System defaults (written by config.sh to /etc/dconf/db/local.d/00-access-os and compiled by
  `dconf update` in config.sh): gtk-theme Breeze-Dark, icon-theme
  breeze-dark, cursor-theme breeze_cursors, color-scheme prefer-dark,
  accent-color orange, and org/gnome/desktop/a11y/applications
  screen-reader-enabled=true so Orca starts at login.
- dconf profile (also written by config.sh, to /etc/dconf/profile/user) adds system-db:local so the
  defaults apply to every user, live and installed.
- Repository (repositories/custom.xml, added 2026-11-29 at Boo15mario's request):
  his own COPR, boo15mario/access-os — "Access OS custom packages and other
  packages that are 3rd party." This is the COPR the access-launcher GitHub
  repo builds into (the repo's .copr/Makefile makes the SRPM; COPR lists
  access-launcher as a package sourced from the GitHub repo, alongside
  universal-startup-manager). Has a fedora-45-x86_64 chroot, so it works in
  this image; imageinclude=true like the other repos.
  Build note (2026-11-29): the dconf files are NOT shipped in the root/
  overlay. The build sandbox stamps new overlay files with a
  user.hatch_tainted xattr that KIWI's overlay rsync cannot remove,
  which fails prepare with rsync code 23. config.sh writes them inside
  the image instead; the result in the image is identical.

## Access OS branding 1.1 + Flathub/Extension Manager (added 2026-12-23)

- access-os-branding 1.1 (own COPR package, bumped from 1.0) adds the
  Access OS wallpaper set — Alek's dark wallpaper, its light twin,
  Sound Rings, Braille Dots and Waveform — under
  /usr/share/backgrounds/access-os/, with GNOME metadata at
  /usr/share/gnome-background-properties/access-os.xml so the set
  appears in the Background settings panel (the first metadata entry
  pairs the light and dark originals; the other three are listed
  individually). Same payload as the Tumbleweed edition's branding
  1.1; the package license is corrected to MIT.
- GDM theme (same package): /etc/dconf/db/gdm.d/00-access-os-gdm sets
  org/gnome/desktop/background picture-uri and picture-uri-dark for
  the gdm user to the Braille Dots wallpaper, so the login screen
  wears the Braille artwork. A dconf system default was chosen over
  patching gnome-shell's theme gresource because a gnome-shell
  package update cannot revert it. The artwork is dark charcoal with
  its bright dot band in the lower half, below the centered login
  dialog, so the greeter's white clock and user list stay
  high-contrast; the greeter accessibility menu and Orca are
  untouched. The package's %posttrans runs `dconf update`, and
  config.sh's own `dconf update` compiles the gdm database during
  the image build as well.
- Extension Manager from Flathub (Alek's direction, 2026-12-23):
  teams/workstation.xml now names the flatpak package explicitly,
  and config.sh installs /usr/libexec/access-os-flathub-setup plus
  access-os-flathub-setup.service, an enabled first-boot oneshot
  that adds the Flathub remote system-wide and installs
  com.mattjakeman.ExtensionManager (Extension Manager by Matt
  Jakeman, app ID verified on Flathub) as a system flatpak,
  stamping /var/lib/access-os/flathub-setup.done on success and
  retrying on later boots until it succeeds. First-boot rather than
  image-time because the build chroot has no guaranteed network
  path to Flathub, and an image-time ostree pull would freeze the
  app and its GNOME platform runtime at build time.
- COPR note: the fedora-45 builders are failing every build in
  buildsrpm (libcap.so.2 bootstrap error) as of 2026-12-23, so
  branding 1.1 was built locally (RPM + SRPM in
  fedora-custom-image/local-repo11/, the Build 11 pattern) and its
  COPR submission waits for the bootstrap fix. Packaging sources
  are in Boo15mario/access-copr under access-os-branding/ (spec +
  README with the source tarball's sha256; tarballs are not
  committed there, per the repo's convention).

## Build 6 installer fixes (staged 2026-12-05, not yet built)

Diagnosis of the two install defects proven on Dec 5, 2026 (v2 installed
system boots to a text login; Build 4 installed system does not boot at
all). Full report with log evidence:
~/workspace/your_files/access-os-build6-installer-fix-report.md
Pristine pre-Build-6 copies of the changed files sit beside them as
config.sh.pre-build6 and CUSTOMIZATIONS.md.pre-build6.

Defect 1 — installed /boot empty (Build 4 only). Anaconda's live
installer builds its kernel list by globbing /boot/vmlinuz-* in the
live image; Build 4's image /boot held only the efi/ and grub2/
skeletons, so the list was empty ("The kernel version list is set to:
[]" in the install journal) and kernel-install, initramfs generation
and BLS entry creation never ran on the target. The v2 and Build 3
images had fully populated /boot directories and installed fine. The
kernel package itself installs correctly in every build; what failed
in Build 4 was the build-time kernel-install run (normally kernel-
core's install scriptlet during KIWI prepare) that populates /boot —
its output was not captured in any surviving build log, so the exact
trigger is unproven; the staged fix makes the build independent of it.
Fix (config.sh, end of file): for every kernel in /usr/lib/modules,
if /boot/vmlinuz-<version> is missing, write a temporary valid
machine-id (kernel-install needs one to name BLS entries) and run
kernel-install add explicitly; then verify /boot/vmlinuz-* and
/boot/loader/entries/*.conf exist and fail the build if they do not;
finally restore /etc/machine-id to 'uninitialized'. Anaconda deletes
the build-time BLS entries on install and regenerates them under the
installed system's own machine-id (proven by the v2 install), so the
temporary build-time id leaves no trace on installed systems.
Recommendation for build6.sh when it is written: add the same /boot
check to the prepared-tree verification step (Step 5b in build5.sh)
as a second, independent guard.

Defect 2 — installed default target flips to multi-user (v2 and
Build 4). Not an image defect: anaconda's services module presets the
installed default target from the installer's own kickstart display
settings — skipx, which any text-mode or serial install sets, presets
multi-user.target before the install starts, and the module's
fallback check (does an installed package provide
service(graphical-login)? — GDM does) is then never consulted. Both
test installs ran the installer in text mode, so both flipped, even
though the image itself defaults to graphical.target. A graphical
install is expected to keep graphical on its own (the same code sets
graphical.target when xconfig startX is in effect), but text-mode and
serial installs are a real path for this distro's users, so the fix
makes graphical unconditional. Fix (config.sh, end of file): ship an
anaconda post-script, /usr/share/anaconda/post-scripts/
90-access-os-graphical-target.ks, whose %post section runs
systemctl set-default graphical.target. Post-scripts run after
anaconda's "Configure systemd default target" task in its install
queue (verified in the Build 4 install journal's task list and in
anaconda's boss/installation.py), so the post-script's setting is
the one that survives.

Related observation, no change staged: Build 4's installer demanded
the root-password spoke before it would begin, v2's did not. Most
likely cause is the Nov 30 os-release rewrite (ID=accessos): anaconda
selects its product configuration from the install environment's
os-release, and with no matching Fedora Workstation product the spoke
defaults differ. It is a cosmetic installer-flow difference, not
connected to either defect above; left alone unless it bothers Boo15mario.

## Build 5 outcome (2026-12-05)

Build 5 completed and PASSED its KVM live boot test the same day.
ISO: 3,803,693,056 bytes, sha256
f0487bdd34b8fd9aa70ac28e4373223ed3004ca23dad943a285b9f217e0b080d,
preserved in build-output-v5/. Live session: system running,
graphical.target active, zero failed units, dbus-broker and polkit
active, GDM + GNOME Shell with liveuser autologin, all six dconf
defaults read back exactly (Breeze-Dark, breeze-dark icons/cursor,
prefer-dark, orange accent, screen-reader-enabled true), Orca
running on boot, os-release NAME="Access OS", Waydroid 1.6.3 with
waydroid-container.service enabled. New in this build and verified
file-by-file in the running system: access-os-branding 1.0-1 and
access-os-plymouth-theme 1.0-3 from Boo15mario's COPR, with
/etc/plymouth/plymouthd.conf Theme=access-os-boot. Caveats: the
Plymouth splash was not visually captured in this test (screendumps
stayed black text mode; service evidence shows Plymouth ran, and
the theme design was visually VM-tested 2026-11-30), and one
deliberate reboot came up degraded on a stock geoclue.service
start-timeout, unrelated to the Access OS packages. No install
test: Build 5 shares Build 4's install defects by design — the
fixes are in Build 6. Full report:
~/workspace/your_files/fedora-45-build5-boot-test-report.md.

## Build 7 (2026-12-06)

Two changes on top of Build 6:

1. The installer is now built from Boo15mario's anaconda fork
   (Boo15mario/anaconda, branch access-os = 45.30 + four changes),
   published in COPR boo15mario/access-os as 45.30-2.accessos.fc45,
   which wins over stock Fedora 45.30-1.fc45 by EVR during prepare.
   The changes: kernel list fallback to /usr/lib/modules; no
   display-mode default-target preset; the accessos product profile
   (inherits fedora-workstation's hidden spokes, so the root-password
   spoke is no longer demanded); liveinst starts Orca when the live
   session's screen-reader setting is on. build7.sh fails the build
   unless the prepared tree carries 45.30-2.accessos, the accessos
   profile, and the liveinst Orca hook.
2. /.buildstamp added via config.sh: the installer's displayed
   product name comes from /.buildstamp (pyanaconda/core/product.py).
   Builds 4-6 shipped no .buildstamp at all, so anaconda fell back to
   Product="anaconda". The image now ships one with
   Product=Access OS, Version=45, IsFinal=true (fork legal audit).
   Note (added during the Build 7 run): COPR gained theme 1.0-4
   (a .plymouth metadata fix, not boot-tested) before Build 7's
   prepare ran, and dnf picked it as newest. Build 7 stays on the
   VM-tested 1.0-3: build7.sh step 5a downgrades the package in the
   prepared tree to 1.0-3.fc45, and step 5b fails the build if the
   tree does not carry 1.0-3.
   PROMOTED 2026-12-10: theme 1.0-4 was boot-tested in a copy of
   the Build 7 tree (build-output-v7-plymouth104/) and passed the
   full Build 7 protocol — live boot all checks green, install test
   6/6, installed initramfs embeds the 1.0-4 theme file; report at
   ~/workspace/your_files/fedora-45-plymouth104-test-report.md.
   Boo15mario approved promotion the same day: from the next build on,
   access-os-plymouth-theme 1.0-4 is the standard — no downgrade
   step, and the tree check must require 1.0-4.fc45. Build 7's own
   ISO and scripts are unchanged and still carry 1.0-3.

## Build 8 (2026-12-12)

One image carrying both the Desktop and Arcade package sets, with an
install-time profile choice (anaconda fork change #5). Changes on top
of Build 7:

1. Four packages added to the image package list in
   teams/workstation.xml (backup: teams/workstation.xml.pre-build8):
   - mame — the arcade emulator (Fedora).
   - retroarch — the multi-system emulator frontend/libretro host
     (RPM Fusion).
   - emulationstation-de — EmulationStation-DE 3.5.0, the arcade
     frontend, packaged in Boo15mario's COPR (boo15mario/access-os).
   - access-os-arcade-config — Boo15mario's COPR package carrying the
     inert arcade templates (see the inertness design below).
   Why: the Arcade profile needs the full emulator + frontend stack
   present in the live image so the installer can offer it; the
   Desktop profile simply never activates it. No ROMs are included.
2. The installer must be the fork build anaconda 45.30-3.accessos
   (Boo15mario/anaconda, branch access-os, COPR boo15mario/access-os):
   changes 1–5 — the four Build 7 changes plus change #5, the Access
   OS profile selector (its own "Access OS Profile" spoke; the choice
   is stored as the AccessOSProfile property on the Services module
   and applied by ApplyAccessOSProfileTask, last in the configuration
   queue). build8.sh / build8-checks.sh fail the build unless
   anaconda-core, anaconda-tui and anaconda-install-env-deps are all
   45.30-3.accessos.
3. Plymouth theme: access-os-plymouth-theme 1.0-4 is the standard
   (promoted 2026-12-10/11 after passing the full Build 7 boot-test
   protocol). There is NO downgrade step in Build 8 — build7.sh's
   step 5a is deleted — and the tree check requires 1.0-4.
4. Inertness design: access-os-arcade-config ships its templates
   inert under /usr/share/access-os/arcade/ (es-de-autostart.desktop,
   es_settings.xml, es_systems.xml). The live image must NOT contain
   /etc/xdg/autostart/es-de.desktop — build8.sh fails the build if it
   is present. Activation happens only on installed systems, via the
   installer's ApplyAccessOSProfileTask, and only when the Arcade
   profile is chosen; the Desktop profile is a zero-write no-op.
5. Tree checks added in build8.sh step 5b (and build8-checks.sh):
   rpm-level presence of mame, retroarch, emulationstation-de and
   access-os-arcade-config; /usr/bin/es-de, /usr/bin/mame and
   /usr/bin/retroarch executable; the three inert templates present
   under /usr/share/access-os/arcade/; /etc/xdg/autostart/es-de.desktop
   absent; the profile-selector spoke
   (pyanaconda/ui/gui/spokes/access_os_profile.py) present in the
   tree; AccessOSProfile present in the tree's services module
   (installation.py or services.py). All Build 7 checks are kept,
   with the Plymouth and anaconda versions updated as above.
6. ISO naming: the pack still produces AccessOS.x86_64-45.iso in
   build-output-build/ (kept, with its .sha256.v8 file); build8.sh
   step 6 also copies it into build-output-v8/ renamed to
   AccessOS-Arcade.x86_64-45.iso and writes the sha256 file for the
   v8 name (AccessOS-Arcade.x86_64-45.iso.sha256). The .buildstamp
   Product stays Access OS.

## Build 9 (2026-12-12)

A rebuild of Build 8 from a clean tree, fixing what the Build 8 test
exposed (report: ~/workspace/your_files/fedora-45-build8-test-report.md),
plus Piper TTS as the default speech voice (item 6). Backups:
CUSTOMIZATIONS.md.pre-build9, config.sh.pre-build9,
teams/workstation.xml.pre-build9. What changes against Build 8 is
the two Access OS packages' versions, the build's tree checks, and
the Piper addition:

1. anaconda 45.30-4.accessos (COPR boo15mario/access-os): fork
   changes 1–5 plus the ES-DE config retarget (fork commit 54111c715
   on access-os, local only, NOT pushed). ES-DE 3.5.0 reads its
   configuration from ~/ES-DE — settings at
   ES-DE/settings/es_settings.xml, custom systems at
   ES-DE/custom_systems/es_systems.xml (getAppDataDirectory() in
   es-core/src/utils/FileSystemUtil.cpp) — but change #5 seeded the
   old ~/.emulationstation layout, which ES-DE 3.5.0 never reads.
   ApplyAccessOSProfileTask now seeds /etc/skel/ES-DE/settings and
   /etc/skel/ES-DE/custom_systems; the autostart entry is unchanged.
   build9.sh / build9-checks.sh fail the build unless anaconda-core,
   anaconda-tui and anaconda-install-env-deps are all
   45.30-4.accessos, and unless the tree's services installation.py
   carries the ~/ES-DE target paths (and no etc/skel/.emulationstation
   seeding path — the word survives only in a historical comment in
   the fork source explaining the retarget).
2. access-os-arcade-config 1.0-2: only the es_systems.xml header
   comment corrected to the ~/ES-DE layout (template content —
   settings values, system definitions, ~/ROMs convention — is
   unchanged; the templates still ship inert under
   /usr/share/access-os/arcade/).
3. Clean-tree rule: Build 8's prepare was interrupted four times
   and repeatedly resumed, and its shipped defects (a stale
   gschemas.compiled missing org.gnome.SessionManager, which
   core-dumped gnome-session on installed systems; a live /boot
   with a kernel but no initramfs and a stray build-host-path BLS
   entry; a GIS first-run crash-loop) are consistent with that
   history. Build 9's prepare starts from a wiped build-output-build
   (run-build-in-buildhost.sh always does this), and if a prepare
   run is killed mid-transaction or the content checks fail, the
   tree is wiped and the build restarted from step 1 — never
   resumed into the pack (one clean restart max).
4. Three strengthened tree checks in build9.sh step 5b (mirrored in
   build9-checks.sh); the build fails if any fails:
   - /boot by content: an initramfs image must exist for the
     shipped kernel, and every BLS entry's linux/initrd paths must
     be root-relative and resolve to files that exist in the tree
     (Build 8's check merely counted entries and passed a stray
     KIWI "Generic" entry pointing at build-host paths).
     FIRST BUILD 9 RUN NOTE: the check caught the real thing on
     attempt 1 — when kernel-core's scriptlet populates /boot
     during prepare, kernel-install runs from the build host with
     the image as installroot and bakes the image root's absolute
     host path into BOTH BLS entries (the Build 8 stray entry was
     the same leak). config.sh therefore now normalizes the
     entries right after the Build 6 /boot block: every linux/
     initrd path is stripped to its /boot-relative form, and
     config.sh fails the build if a path still does not resolve
     to a file in /boot. (Installs were never affected — anaconda
     regenerates the entries under the target's machine-id.)
   - Schema cache by content: the image's
     /usr/share/glib-2.0/schemas/gschemas.compiled must contain
     org.gnome.SessionManager and the org.freedesktop.Tracker3
     schemas (checked with strings on the compiled cache, not just
     the XML files' presence).
   - The ES-DE retarget check from item 1.
   All Build 8 checks are kept (Plymouth 1.0-4 required, arcade
   packages and binaries present, templates inert, live autostart
   absent, .buildstamp Product=Access OS, six gsettings defaults
   verified live in testing).
5. ISO naming as in Build 8, into build-output-v9/ (sha256 files
   carry the .v9 suffix). The .buildstamp Product stays Access OS.
6. Piper TTS by default (added at Boo15mario's request, 2026-12-12):
   Orca speaks through Piper instead of espeak-ng.
   - Binary: NO new package was needed — Fedora 45 ships Piper
     itself as python3-piper-tts 1.4.2-5.fc45 (source
     python-piper-tts, upstream OHF-voice/piper1-gpl; provides
     /usr/bin/piper; distinct from the unrelated mouse tool also
     named "piper"). Its onnxruntime is Fedora's own
     (python3-onnxruntime 1.26.0) — the dependency resolves
     entirely inside Fedora, no vendoring, no repackage. Added to
     teams/workstation.xml.
   - Voice: piper-voice-en-us 1.0-1 (Boo15mario's COPR, build 11480315),
     noarch, Requires python3-piper-tts. Ships the official
     en_US-ryan-high voice (.onnx 120,786,792 bytes + .onnx.json)
     at /usr/share/piper/voices/. Chosen over en_US-lessac-medium
     (63 MB) on size: ~121 MB is reasonable in a ~3.9 GB image.
     LICENSING NOTE: the piper-voices repo declares MIT, but the
     ryan-high model card states its RyanSpeech training dataset
     is CC BY-NC-SA 4.0; the package License is recorded as
     "MIT AND CC-BY-NC-SA-4.0". The non-commercial term deserves a
     conscious decision before any commercial use of the voice;
     lessac is the drop-in fallback if that ever matters.
     Packaging record: ~/workspace/piper-packaging/REPORT.md,
     including a passed synthesis smoke test (a 182,316-byte WAV
     produced in the build chroot; piper 1.4.2 phonemizes via the
     system libespeak-ng and Fedora's espeak-ng-data, no extra
     data files needed).
   - Wiring (config.sh, heredoc route as always): writes
     /etc/speech-dispatcher/modules/piper.conf — a speech-dispatcher
     0.12.1 generic-module (sd_generic) config grounded in the
     shipped generic configs: GenericExecuteSynth runs
     `printf %s '$DATA' | piper --model
     /usr/share/piper/voices/$VOICE.onnx -f $TMPDIR/piper-speak.wav
     && $PLAY_COMMAND $TMPDIR/piper-speak.wav`; AddVoice en/MALE1 =
     en_US-ryan-high; DefaultVoice en_US-ryan-high — and edits
     /etc/speech-dispatcher/speechd.conf to add
     AddModule "piper" "sd_generic" "piper.conf" and
     DefaultModule piper. espeak-ng is untouched: its module stays
     registered and is speech-dispatcher 0.12's hardcoded fallback.
     Known v1 limitation: no speech-rate mapping (piper's
     --length-scale is not wired to speechd rate in this config).
     LIVE-TEST FIX (2026-12-12): the first Build 9 ISO's live test
     caught two defects in the original config — piper 1.4.2
     without -f plays audio itself (ffplay) instead of streaming,
     so the module crashed and speechd fell back to espeak-ng; and
     the GenericPunct* lines with empty arguments are rejected by
     0.12.1's parser (even the shipped mimic3 file's own
     GenericPunctNone "" fails when actually loaded), so they are
     omitted entirely. The temp-file execution form follows the
     shipped dtk-generic.conf: streaming piper's stdout into
     $PLAY_COMMAND (paplay) also died in the module-child context
     in chroot verification, while the temp-file form passed a
     full chroot speechd test (module loaded, spd-say default and
     explicit both clean, module stayed alive). The corrected
     config was rebuilt into the final Build 9 ISO; see
     ~/workspace/piper-packaging/REPORT.md's addendum.
   - Tree checks (build9.sh / build9-checks.sh): python3-piper-tts,
     piper-voice-en-us 1.0-1, speech-dispatcher and espeak-ng
     installed (rpm-level); /usr/bin/piper and /usr/bin/espeak-ng
     executable; the voice .onnx + .onnx.json present at
     /usr/share/piper/voices/ with the .onnx over 100 MB;
     piper.conf present with GenericExecuteSynth pointing at the
     voice directory; espeak-ng.conf still present; speechd.conf
     registers the piper module and sets DefaultModule piper.

## muse-cli (added 2026-12-14, for the next build)

At Boo15mario's request (2026-12-14): the community terminal client for his
personal Muse agent, so he can talk to his agent from a terminal on
Access OS the same way he now can from his desktop.

- Package: **muse-cli 0.3.33-1.fc45** (x86_64), from Boo15mario's own COPR
  (boo15mario/access-os), **COPR build 11489660: succeeded**
  (fedora-45-x86_64). Added to teams/workstation.xml (type="image")
  next to the Piper packages; it first ships in the next image build
  after Build 9 — no image build was started for this change.
- Upstream: github.com/nikships/muse-cli (PyPI `muse-cli`), MIT, an
  unofficial community client (not a Meta product). The optional
  voice-call extra is not packaged; without Bun, muse-cli opens its
  plain line-by-line chat, which is the screen-reader-friendly mode.
- Packaging design: bundled private-directory RPM. The upstream
  wheels for muse-cli and its full Python dependency closure
  (curl-cffi 0.17.1, noiseprotocol 0.3.1, protobuf 7.37.0,
  cryptography 51.0.1, cffi 2.1.1 (cp315 build — Fedora 45's system
  Python is 3.15), pycparser 3.12, certifi 2026.11.20) are SRPM
  sources, installed offline at build time into /usr/lib/muse-cli;
  /usr/bin/muse-cli is a shell launcher running `python3 -m muse_cli`
  with that directory on PYTHONPATH. Requires python(abi) = 3.15.
  Verified before the COPR submission by a local chroot build +
  install test: `muse-cli --version` prints "muse-cli 0.3.33" and
  the bundled modules import cleanly.
- Packaging sources are staged for Boo15mario's repo
  github.com/Boo15mario/access-copr under `muse-cli/` (spec, launcher,
  README, .copr/Makefile); the vendored wheels are not in git (their
  PyPI sha256 sums are recorded in the spec header). NOTE: the push
  to access-copr is still pending — the GitHub approval card timed
  out unanswered on 2026-12-14, so nothing has been pushed yet; the
  staged files are in ~/workspace/muse-cli-packaging/repo/muse-cli/.
  Packaging workspace and full report:
  ~/workspace/muse-cli-packaging/ (REPORT.md).
- Runtime note: each user does their own one-time login on the
  installed system (sign in at muse.ai in Firefox, then
  `muse-cli auth export`); the package ships no credentials.

## Optional Kokoro voice (teams/kokoro.xml) — Boo15mario, 2026-12-24

Opt-in profiles Workstation-Kokoro-Live and Workstation-Kokoro-Disk:
the Workstation profiles plus the linux-tts package set and the
Kokoro-82M model (audiocpp-tts-model-kokoro-mul) from the access-os
COPR. Not referenced by the default profiles, and selecting one does
not change the speech default — config.sh still sets Piper as
DefaultModule for everyone; the user switches per user as documented
in ../KOKORO.md. Packaging: github.com/Boo15mario/access-copr.
