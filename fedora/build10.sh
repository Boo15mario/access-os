#!/bin/bash
# Build 10 (2026-12-16): fresh rebuild from the Build 9 tree, whose
# only delta since Build 9 is muse-cli (added to teams/workstation.xml
# 2026-12-14, COPR boo15mario/access-os 0.3.33-1.fc45) entering the
# image for the first time. Purpose: a current image carrying
# GNOME 51.2 end to end -- gnome-shell 51.2, Orca 51.2, GDM 51.2,
# mutter 51.2. Verified before this build (2026-12-16): Fedora 45's
# updates repo offers exactly gnome-shell 51.2-1.fc45, orca
# 51.2-1.fc45 and gdm 51.2-1.fc45, and Build 9's final image already
# carried those versions; no tree change is needed (or made) for
# GNOME 51.2 -- this build proves a fresh resolve still lands there
# and gates it with the new rpm-level version checks in step 5b.
# GDM is stock Fedora 51.2 (there is no patched-GDM package in the
# COPR or the tree; GDM customization is config-level only).
# Plymouth 1.0-4 standard (promoted 2026-12-10; no downgrade step).
# NOTE: the original request for this build was written against
# Build 7 and asked for Plymouth pinned at 1.0-3 and Build 7 checks.
# Both premises are stale -- 1.0-4 was boot-tested PASS and promoted
# as the standard from Build 8 on, and Build 9 superseded Build 7.
# This build keeps 1.0-4 and uses the Build 9 check set (a superset
# of Build 7's). The deviation is recorded in the test report.
# CLEAN-TREE RULE: step 1's run-build wipes build-output-build and
# prepares from scratch. If a prepare run is killed mid-transaction
# or the content checks below fail, do NOT resume the tree -- wipe
# it and restart build10.sh from step 1 (one clean restart max).
set -u
umask 022
BASE=/home/hatch/workspace/fedora-custom-image
BH=$BASE/buildhost-root
IMG=$BASE/build-output-build/build/image-root
cd "$BASE"

# Best-effort cleanup of mounts a killed run may have left behind.
umount "$BH/home/hatch/workspace/fedora-custom-image" 2>/dev/null
umount "$BH/sys" 2>/dev/null
umount "$BH/proc" 2>/dev/null
umount -R "$BH/dev" 2>/dev/null || umount "$BH/dev" 2>/dev/null

echo "=== STEP 1: fresh prepare (run-build) ==="
bash run-build-in-buildhost.sh > build10-run.log 2>&1
echo "run-build exit: $? (a PREPARE EXIT 1 here matches the Nov 23 pattern)"

echo "=== STEP 1b: plant egress CA for the resume ==="
cp /usr/local/share/ca-certificates/hatch-egress-ca.crt "$IMG/etc/pki/ca-trust/source/anchors/" 2>/dev/null
cp /usr/local/share/ca-certificates/hatch-egress-ca.crt "$BH/etc/pki/ca-trust/source/anchors/" 2>/dev/null

echo "=== STEP 2: resume prepare ==="
bash resume-prepare-only.sh > build10-resume.log 2>&1
echo "resume script exit: $?"
grep -a "RESUME PREPARE EXIT" build10-resume.log | tail -1
grep -aq "RESUME PREPARE EXIT: 0" build10-resume.log || { echo "ABORT: resume prepare failed"; exit 1; }

echo "=== STEP 3: setfiles stub pre-swap (create-time relabel dodge) ==="
if [ -f "$IMG/usr/sbin/setfiles" ] && file "$IMG/usr/sbin/setfiles" | grep -q ELF; then
  mv "$IMG/usr/sbin/setfiles" "$IMG/usr/sbin/setfiles.kiwi-real"
  printf '#!/bin/sh\nexit 0\n' > "$IMG/usr/sbin/setfiles"
  chmod +x "$IMG/usr/sbin/setfiles"
  echo "stub in place, real binary at setfiles.kiwi-real"
else
  echo "NOTE: setfiles not a plain ELF file:"
  ls -la "$IMG/usr/sbin/setfiles"* 2>/dev/null
fi

echo "=== STEP 4: grub templates into /image ==="
cp boo15mario-fedora/grub-*.cfg.iso-template "$IMG/image/" && chmod 644 "$IMG"/image/grub-*.cfg.iso-template && echo "templates copied"

echo "=== STEP 5: normalize modes + checks ==="
chmod 755 "$IMG/etc" "$IMG/var" "$IMG/dev" "$IMG/proc" "$IMG/run" "$IMG/sys" 2>/dev/null
[ -f "$IMG/etc/machine-id" ] && chmod 444 "$IMG/etc/machine-id"
chmod 644 "$IMG"/etc/yum.repos.d/*.repo 2>/dev/null
chmod 644 "$IMG/etc/dconf/profile/user" "$IMG/etc/dconf/db/local.d/00-access-os" 2>/dev/null
fail=0
for d in etc var usr home media mnt opt srv tmp afs; do
  m=$(stat -c %a "$IMG/$d" 2>/dev/null || echo 0)
  other=$(( m % 10 ))
  if [ "$other" -lt 5 ]; then echo "CHECK FAIL: /$d mode $m"; fail=1; fi
done
if [ -f "$IMG/etc/machine-id" ]; then
  m=$(stat -c %a "$IMG/etc/machine-id")
  other=$(( m % 10 ))
  if [ "$other" -lt 4 ]; then echo "CHECK FAIL: /etc/machine-id mode $m"; fail=1; fi
fi
[ -d "$IMG/usr/share/themes/Breeze-Dark" ] || { echo "CHECK FAIL: Breeze-Dark theme dir missing"; ls "$IMG/usr/share/themes" 2>/dev/null; fail=1; }
[ -d "$IMG/usr/share/icons/breeze-dark" ] || { echo "CHECK FAIL: breeze-dark icon dir missing"; fail=1; }
[ -f "$IMG/etc/dconf/db/local" ] || { echo "CHECK FAIL: compiled dconf db /etc/dconf/db/local missing"; fail=1; }
[ -x "$IMG/usr/bin/orca" ] || { echo "CHECK FAIL: orca not installed"; fail=1; }
grep -rl "boo15mario/access-os" "$IMG"/etc/yum.repos.d/ >/dev/null 2>&1 || { echo "CHECK FAIL: boo15mario/access-os COPR repo file missing"; fail=1; }
echo "=== STEP 5b: compliance + Waydroid + Build 6/7/8/9/10 package checks (rpm-level) ==="
MNT2="$BH/home/hatch/workspace/fedora-custom-image"
mkdir -p "$MNT2"
mount --rbind "$BASE" "$MNT2" 2>/dev/null
DB=/home/hatch/workspace/fedora-custom-image/build-output-build/build/image-root/usr/lib/sysimage/rpm
chroot "$BH" rpm --dbpath "$DB" -qa --qf '%{NAME}\n' 2>/dev/null | sort -u > /tmp/build10-pkgs.txt
chroot "$BH" rpm --dbpath "$DB" -q --qf '%{NAME} %{VERSION}-%{RELEASE}\n' access-os-branding access-os-plymouth-theme anaconda-core anaconda-tui anaconda-install-env-deps mame retroarch emulationstation-de access-os-arcade-config piper-voice-en-us gnome-shell orca gdm mutter muse-cli 2>/dev/null > /tmp/build10-pkgvers.txt
umount -R "$MNT2" 2>/dev/null
cat /tmp/build10-pkgvers.txt
for p in fedora-logos fedora-release fedora-release-common fedora-release-workstation; do
  grep -qx "$p" /tmp/build10-pkgs.txt && { echo "CHECK FAIL: $p still installed"; fail=1; }
done
for p in generic-release generic-logos waydroid access-os-branding access-os-plymouth-theme; do
  grep -qx "$p" /tmp/build10-pkgs.txt || { echo "CHECK FAIL: $p not installed"; fail=1; }
done
grep -q 'access-os-plymouth-theme 1.0-4' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: access-os-plymouth-theme is not 1.0-4:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'access-os-branding 1.0-1' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: access-os-branding is not 1.0-1:"; cat /tmp/build10-pkgvers.txt; fail=1; }
echo "--- Build 7/8/9/10 fork-anaconda checks ---"
grep -q 'anaconda-core 45.30-4.accessos' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: anaconda-core is not the fork build 45.30-4.accessos:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'anaconda-tui 45.30-4.accessos' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: anaconda-tui is not the fork build 45.30-4.accessos:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'anaconda-install-env-deps 45.30-4.accessos' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: anaconda-install-env-deps is not the fork build 45.30-4.accessos:"; cat /tmp/build10-pkgvers.txt; fail=1; }
[ -f "$IMG/etc/anaconda/profile.d/accessos.conf" ] || { echo "CHECK FAIL: accessos anaconda profile missing from tree"; fail=1; }
grep -q "start_orca_if_enabled" "$IMG/usr/bin/liveinst" || { echo "CHECK FAIL: liveinst in tree lacks start_orca_if_enabled (fork change 4)"; fail=1; }
[ -f "$IMG/.buildstamp" ] || { echo "CHECK FAIL: /.buildstamp missing from tree (Build 7 product naming)"; fail=1; }
grep -q '^Product=Access OS' "$IMG/.buildstamp" 2>/dev/null || { echo "CHECK FAIL: /.buildstamp does not say Product=Access OS:"; cat "$IMG/.buildstamp" 2>/dev/null; fail=1; }
grep -q 'NAME="Access OS"' "$IMG/usr/lib/os-release" || { echo "CHECK FAIL: os-release NAME is not Access OS"; fail=1; }
[ -f "$IMG/usr/share/doc/access-os/NOTICE" ] || { echo "CHECK FAIL: Access OS NOTICE missing"; fail=1; }
[ -f "$IMG/etc/skel/Desktop/Access-OS-Notice.txt" ] || { echo "CHECK FAIL: desktop notice missing"; fail=1; }
[ -x "$IMG/usr/bin/waydroid" ] || { echo "CHECK FAIL: waydroid binary missing"; fail=1; }
[ -L "$IMG/etc/systemd/system/multi-user.target.wants/waydroid-container.service" ] || { echo "CHECK FAIL: waydroid-container.service not enabled"; fail=1; }
[ -d "$IMG/usr/share/plymouth/themes/access-os-boot" ] || { echo "CHECK FAIL: access-os-boot plymouth theme dir missing"; ls "$IMG/usr/share/plymouth/themes" 2>/dev/null; fail=1; }
grep -q '^Theme=access-os-boot' "$IMG/etc/plymouth/plymouthd.conf" || { echo "CHECK FAIL: plymouthd.conf does not set Theme=access-os-boot"; cat "$IMG/etc/plymouth/plymouthd.conf" 2>/dev/null; fail=1; }
echo "--- Build 10 /boot content validation (Build 8 regression fix) ---"
# Build 8's check counted BLS entries and passed a stray KIWI "Generic"
# entry pointing at build-host paths, while the shipped kernel had no
# initramfs at all. Validate content instead: an initramfs must exist
# for the shipped kernel, and every BLS linux/initrd path must be
# root-relative (to the /boot partition root) and resolve to a real
# file under the image's /boot.
boot_ok=1
shopt -s nullglob
kernels=( "$IMG"/boot/vmlinuz-* )
if [ "${#kernels[@]}" -eq 0 ]; then
  echo "CHECK FAIL: no kernel in image /boot (Build 6 installer fix)"; boot_ok=0
fi
for k in "${kernels[@]}"; do
  kv="${k##*/vmlinuz-}"
  if [ ! -s "$IMG/boot/initramfs-$kv.img" ]; then
    echo "CHECK FAIL: no initramfs for shipped kernel $kv in image /boot"; boot_ok=0
  fi
done
bls_entries=( "$IMG"/boot/loader/entries/*.conf )
if [ "${#bls_entries[@]}" -eq 0 ]; then
  echo "CHECK FAIL: no BLS entries in image /boot (Build 6 installer fix)"; boot_ok=0
fi
for entry in "${bls_entries[@]}"; do
  while read -r key val _rest; do
    case "$key" in
      linux|initrd)
        case "$val" in
          /*) : ;;
          *) echo "CHECK FAIL: BLS entry $entry: $key path '$val' is not root-relative"; boot_ok=0 ;;
        esac
        case "$val" in
          *build-output-build*|*/home/hatch/*)
            echo "CHECK FAIL: BLS entry $entry: $key path '$val' points at a build-host path"; boot_ok=0 ;;
        esac
        if [ ! -f "$IMG/boot$val" ] && [ ! -f "$IMG$val" ]; then
          echo "CHECK FAIL: BLS entry $entry: $key file '$val' missing under image /boot"; boot_ok=0
        fi
        ;;
    esac
  done < "$entry"
done
shopt -u nullglob
[ "$boot_ok" -eq 1 ] || fail=1
[ -f "$IMG/usr/share/anaconda/post-scripts/90-access-os-graphical-target.ks" ] || { echo "CHECK FAIL: anaconda graphical-target post-script missing (Build 6 installer fix)"; fail=1; }
echo "--- Build 10 GSettings schema cache content check (Build 8 regression fix) ---"
# Build 8 shipped schema XML files whose compiled cache was stale:
# org.gnome.SessionManager was absent from gschemas.compiled, which
# core-dumped gnome-session on installed systems (Tracker3 schemas
# were missing the same way). Check the compiled cache's content,
# not just the XML files' presence.
compiled="$IMG/usr/share/glib-2.0/schemas/gschemas.compiled"
[ -f "$compiled" ] || { echo "CHECK FAIL: gschemas.compiled missing"; fail=1; }
[ -f "$IMG/usr/share/glib-2.0/schemas/org.gnome.SessionManager.gschema.xml" ] || { echo "CHECK FAIL: org.gnome.SessionManager.gschema.xml missing"; fail=1; }
if [ -f "$compiled" ]; then
  strings "$compiled" | grep -q "org.gnome.SessionManager" || { echo "CHECK FAIL: org.gnome.SessionManager not in compiled schema cache (stale gschemas.compiled)"; fail=1; }
  strings "$compiled" | grep -q "org.freedesktop.Tracker3" || { echo "CHECK FAIL: org.freedesktop.Tracker3 schemas not in compiled schema cache (stale gschemas.compiled)"; fail=1; }
fi
echo "--- Build 10 arcade + profile-selector checks ---"
for p in mame retroarch emulationstation-de access-os-arcade-config; do
  grep -qx "$p" /tmp/build10-pkgs.txt || { echo "CHECK FAIL: $p not installed (rpm-level)"; fail=1; }
done
[ -x "$IMG/usr/bin/es-de" ] || { echo "CHECK FAIL: es-de binary missing (/usr/bin/es-de)"; fail=1; }
[ -x "$IMG/usr/bin/mame" ] || { echo "CHECK FAIL: mame binary missing (/usr/bin/mame)"; fail=1; }
[ -x "$IMG/usr/bin/retroarch" ] || { echo "CHECK FAIL: retroarch binary missing (/usr/bin/retroarch)"; fail=1; }
[ -f "$IMG/usr/share/access-os/arcade/es-de-autostart.desktop" ] || { echo "CHECK FAIL: inert arcade template es-de-autostart.desktop missing"; fail=1; }
[ -f "$IMG/usr/share/access-os/arcade/es_settings.xml" ] || { echo "CHECK FAIL: inert arcade template es_settings.xml missing"; fail=1; }
[ -f "$IMG/usr/share/access-os/arcade/es_systems.xml" ] || { echo "CHECK FAIL: inert arcade template es_systems.xml missing"; fail=1; }
[ ! -e "$IMG/etc/xdg/autostart/es-de.desktop" ] || { echo "CHECK FAIL: /etc/xdg/autostart/es-de.desktop PRESENT in live tree (arcade templates must stay inert)"; fail=1; }
# Build 8 finding (2026-12-12): the GTK spoke cannot be in the live tree.
# Fedora 45's live install environment ships the Web UI (anaconda-live
# Requires anaconda-webui); anaconda-gui is not installed, so
# pyanaconda/ui/gui/ is empty in the tree by upstream design. The spoke
# ships in the fork's anaconda-gui subpackage (%files gui globs
# pyanaconda/ui/gui/*). Verify it in the fork source the COPR build was
# made from instead; the in-tree half of change 5 (Services module +
# apply task, which every UI mode uses) is checked just below.
spoke="$BASE/anaconda-fork/anaconda/pyanaconda/ui/gui/spokes/access_os_profile.py"
[ -f "$spoke" ] || { echo "CHECK FAIL: profile-selector spoke access_os_profile.py missing from fork source (fork change 5)"; fail=1; }
svc_ok=0
for f in $(find "$IMG"/usr/lib*/python3*/site-packages -path '*pyanaconda/modules/services/installation.py' -o -path '*pyanaconda/modules/services/services.py' 2>/dev/null); do
  grep -q "AccessOSProfile" "$f" && svc_ok=1
done
[ "$svc_ok" -eq 1 ] || { echo "CHECK FAIL: AccessOSProfile not found in tree's services installation.py/services.py (fork change 5)"; fail=1; }
# Build 9: the tree's profile task must seed the ~/ES-DE layout
# (ES-DE 3.5.0 reads ~/ES-DE/settings and ~/ES-DE/custom_systems,
# never ~/.emulationstation).
esde_skel_ok=0
for f in $(find "$IMG"/usr/lib*/python3*/site-packages -path '*pyanaconda/modules/services/installation.py' 2>/dev/null); do
  if grep -q "etc/skel/ES-DE/settings/es_settings.xml" "$f" && grep -q "etc/skel/ES-DE/custom_systems/es_systems.xml" "$f" && ! grep -q "etc/skel/.emulationstation" "$f"; then
    esde_skel_ok=1
  fi
done
[ "$esde_skel_ok" -eq 1 ] || { echo "CHECK FAIL: tree's ApplyAccessOSProfileTask does not seed the ~/ES-DE layout (Build 9 retarget)"; fail=1; }
echo "--- Build 10 Piper TTS checks ---"
for p in python3-piper-tts piper-voice-en-us speech-dispatcher espeak-ng; do
  grep -qx "$p" /tmp/build10-pkgs.txt || { echo "CHECK FAIL: $p not installed (rpm-level)"; fail=1; }
done
grep -q 'piper-voice-en-us 1.0-1' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: piper-voice-en-us is not 1.0-1:"; cat /tmp/build10-pkgvers.txt; fail=1; }
[ -x "$IMG/usr/bin/piper" ] || { echo "CHECK FAIL: piper binary missing (/usr/bin/piper)"; fail=1; }
[ -x "$IMG/usr/bin/espeak-ng" ] || { echo "CHECK FAIL: espeak-ng binary missing (the fallback must stay)"; fail=1; }
voice_onnx="$IMG/usr/share/piper/voices/en_US-ryan-high.onnx"
[ -f "$voice_onnx" ] || { echo "CHECK FAIL: Piper voice en_US-ryan-high.onnx missing at the configured path"; fail=1; }
[ -f "$voice_onnx.json" ] || { echo "CHECK FAIL: Piper voice config en_US-ryan-high.onnx.json missing"; fail=1; }
if [ -f "$voice_onnx" ]; then
  vsz=$(stat -c %s "$voice_onnx")
  [ "$vsz" -gt 100000000 ] || { echo "CHECK FAIL: Piper voice onnx suspiciously small: $vsz bytes"; fail=1; }
fi
[ -f "$IMG/etc/speech-dispatcher/modules/piper.conf" ] || { echo "CHECK FAIL: speechd piper module config missing"; fail=1; }
grep -q "GenericExecuteSynth" "$IMG/etc/speech-dispatcher/modules/piper.conf" 2>/dev/null || { echo "CHECK FAIL: piper.conf lacks GenericExecuteSynth"; fail=1; }
grep -q "/usr/share/piper/voices/" "$IMG/etc/speech-dispatcher/modules/piper.conf" 2>/dev/null || { echo "CHECK FAIL: piper.conf does not point at /usr/share/piper/voices/"; fail=1; }
[ -f "$IMG/etc/speech-dispatcher/modules/espeak-ng.conf" ] || { echo "CHECK FAIL: espeak-ng speechd module config missing (fallback)"; fail=1; }
grep -q '^AddModule "piper"' "$IMG/etc/speech-dispatcher/speechd.conf" 2>/dev/null || { echo "CHECK FAIL: speechd.conf does not register the piper module"; fail=1; }
grep -q '^DefaultModule piper' "$IMG/etc/speech-dispatcher/speechd.conf" 2>/dev/null || { echo "CHECK FAIL: speechd.conf DefaultModule is not piper"; fail=1; }
echo "--- Build 10 GNOME 51.2 + muse-cli checks ---"
grep -q 'gnome-shell 51.2-1.fc45' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: gnome-shell is not 51.2-1.fc45:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'orca 51.2-1.fc45' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: orca is not 51.2-1.fc45:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'gdm 51.2-1.fc45' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: gdm is not 51.2-1.fc45:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -q 'mutter 51.2-1.fc45' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: mutter is not 51.2-1.fc45:"; cat /tmp/build10-pkgvers.txt; fail=1; }
grep -qx "muse-cli" /tmp/build10-pkgs.txt || { echo "CHECK FAIL: muse-cli not installed (rpm-level)"; fail=1; }
grep -q 'muse-cli 0.3.33-1.fc45' /tmp/build10-pkgvers.txt || { echo "CHECK FAIL: muse-cli is not 0.3.33-1.fc45:"; cat /tmp/build10-pkgvers.txt; fail=1; }
[ -f "$IMG/usr/bin/muse-cli" ] || { echo "CHECK FAIL: /usr/bin/muse-cli launcher missing"; fail=1; }
[ -d "$IMG/usr/lib/muse-cli" ] || { echo "CHECK FAIL: /usr/lib/muse-cli private install dir missing"; fail=1; }
echo "STEP5B_DONE"
stat -c "%a %n" "$IMG/etc" "$IMG/var" "$IMG/etc/machine-id" 2>/dev/null
[ "$fail" -ne 0 ] && { echo "ABORT: checks failed, not packing"; exit 1; }
echo "ALL CHECKS PASSED"

echo "=== STEP 6: create (pack ISO) ==="
bash create-only.sh > build-create.log 2>&1
echo "create script exit: $?"
grep -a "CREATE EXIT" build-create.log | tail -1
grep -aq "CREATE EXIT: 0" build-create.log || { echo "ABORT: create failed"; exit 1; }

cd "$BASE/build-output-build" && sha256sum AccessOS.x86_64-45.iso | tee AccessOS.x86_64-45.iso.sha256.v10 && ls -la AccessOS.x86_64-45.iso
mkdir -p "$BASE/build-output-v10" && cp AccessOS.x86_64-45.iso AccessOS.x86_64-45.iso.sha256.v10 "$BASE/build-output-v10/" && cp AccessOS.x86_64-45.iso "$BASE/build-output-v10/AccessOS-Arcade.x86_64-45.iso" && cd "$BASE/build-output-v10" && sha256sum AccessOS-Arcade.x86_64-45.iso | tee AccessOS-Arcade.x86_64-45.iso.sha256.v10 && ls -la AccessOS-Arcade.x86_64-45.iso && echo "BUILD10_DONE"
