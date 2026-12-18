#!/bin/bash
# Access OS WM Edition build (2026-12-17): builds the separate WM
# ISO from the boo15mario-fedora-wm/ KIWI description (MiracleWM +
# greetd/waygreet + the Access OS GTK shell), modelled on build10.sh
# for the main image: same build host, same prepare/resume/pack
# flow, WM-specific checks. Output goes to build-output-wm/ so the
# main image's build-output-build/ is never touched.
#
# STATUS: the description is complete, but a build is NOT expected
# to produce a working session yet -- the WM component packages
# (wayshell, waygreet, waytray, waynotify, waysounds, wayosd,
# waylock, wayclip, procwatch, wayvol, xdg-chooser,
# access-os-config-wm) do not exist in the COPR yet. They are a
# commented-out placeholder block in
# boo15mario-fedora-wm/teams/accessos-wm.xml, NOT package entries,
# so this build resolves and packs -- but the resulting session
# would have greetd with no greeter and a MiracleWM session with
# no Access OS shell. Run a real build only once the packaging
# TODO in WM-EDITION.md is done. This script exists so the build
# is ready the day the packages land.
# CLEAN-TREE RULE (same as build10.sh): step 1's run-build wipes
# build-output-wm and prepares from scratch. If a prepare run is
# killed mid-transaction or the content checks below fail, do NOT
# resume the tree -- wipe it and restart build-wm.sh from step 1
# (one clean restart max).
set -u
umask 022
BASE=/home/hatch/workspace/fedora-custom-image
BH=$BASE/buildhost-root
IMG=$BASE/build-output-wm/build/image-root
cd "$BASE"

# Best-effort cleanup of mounts a killed run may have left behind.
umount "$BH/home/hatch/workspace/fedora-custom-image" 2>/dev/null
umount "$BH/sys" 2>/dev/null
umount "$BH/proc" 2>/dev/null
umount -R "$BH/dev" 2>/dev/null || umount "$BH/dev" 2>/dev/null

echo "=== STEP 1: fresh prepare (run-build) ==="
bash run-build-in-buildhost-wm.sh > build-wm-run.log 2>&1
echo "run-build exit: $? (a PREPARE EXIT 1 here matches the Nov 23 pattern)"

echo "=== STEP 1b: plant egress CA for the resume ==="
cp /usr/local/share/ca-certificates/hatch-egress-ca.crt "$IMG/etc/pki/ca-trust/source/anchors/" 2>/dev/null
cp /usr/local/share/ca-certificates/hatch-egress-ca.crt "$BH/etc/pki/ca-trust/source/anchors/" 2>/dev/null

echo "=== STEP 2: resume prepare ==="
bash resume-prepare-only.sh > build-wm-resume.log 2>&1
echo "resume script exit: $?"
grep -a "RESUME PREPARE EXIT" build-wm-resume.log | tail -1
grep -aq "RESUME PREPARE EXIT: 0" build-wm-resume.log || { echo "ABORT: resume prepare failed"; exit 1; }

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
cp boo15mario-fedora-wm/grub-*.cfg.iso-template "$IMG/image/" && chmod 644 "$IMG"/image/grub-*.cfg.iso-template && echo "templates copied"

echo "=== STEP 5: normalize modes + checks ==="
chmod 755 "$IMG/etc" "$IMG/var" "$IMG/dev" "$IMG/proc" "$IMG/run" "$IMG/sys" 2>/dev/null
[ -f "$IMG/etc/machine-id" ] && chmod 444 "$IMG/etc/machine-id"
chmod 644 "$IMG"/etc/yum.repos.d/*.repo 2>/dev/null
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
[ -x "$IMG/usr/bin/orca" ] || { echo "CHECK FAIL: orca not installed"; fail=1; }
grep -rl "boo15mario/access-os" "$IMG"/etc/yum.repos.d/ >/dev/null 2>&1 || { echo "CHECK FAIL: boo15mario/access-os COPR repo file missing"; fail=1; }
echo "=== STEP 5b: WM edition package + content checks (rpm-level) ==="
MNT2="$BH/home/hatch/workspace/fedora-custom-image"
mkdir -p "$MNT2"
mount --rbind "$BASE" "$MNT2" 2>/dev/null
DB=/home/hatch/workspace/fedora-custom-image/build-output-wm/build/image-root/usr/lib/sysimage/rpm
chroot "$BH" rpm --dbpath "$DB" -qa --qf '%{NAME}\n' 2>/dev/null | sort -u > /tmp/build-wm-pkgs.txt
chroot "$BH" rpm --dbpath "$DB" -q --qf '%{NAME} %{VERSION}-%{RELEASE}\n' miracle-wm greetd orca piper-voice-en-us anaconda-core access-os-plymouth-theme access-os-branding 2>/dev/null > /tmp/build-wm-pkgvers.txt
umount -R "$MNT2" 2>/dev/null
cat /tmp/build-wm-pkgvers.txt
# The WM edition must NOT carry the GNOME desktop or GDM, and must
# not carry any Fedora branding package (trademark compliance).
for p in gnome-shell gdm mutter fedora-logos fedora-release fedora-release-common fedora-release-workstation fedora-release-miraclewm; do
  grep -qx "$p" /tmp/build-wm-pkgs.txt && { echo "CHECK FAIL: $p still installed"; fail=1; }
done
for p in generic-release generic-logos miracle-wm greetd orca speech-dispatcher espeak-ng python3-piper-tts piper-voice-en-us gtk4-layer-shell wireplumber brightnessctl waydroid access-os-branding access-os-plymouth-theme muse-cli blindpilot; do
  grep -qx "$p" /tmp/build-wm-pkgs.txt || { echo "CHECK FAIL: $p not installed"; fail=1; }
done
grep -q 'access-os-plymouth-theme 1.0-4' /tmp/build-wm-pkgvers.txt || { echo "CHECK FAIL: access-os-plymouth-theme is not 1.0-4:"; cat /tmp/build-wm-pkgvers.txt; fail=1; }
grep -q 'anaconda-core 45.30-4.accessos' /tmp/build-wm-pkgvers.txt || { echo "CHECK FAIL: anaconda-core is not the fork build 45.30-4.accessos:"; cat /tmp/build-wm-pkgvers.txt; fail=1; }
[ -f "$IMG/etc/anaconda/profile.d/accessos.conf" ] || { echo "CHECK FAIL: accessos anaconda profile missing from tree"; fail=1; }
grep -q "start_orca_if_enabled" "$IMG/usr/bin/liveinst" || { echo "CHECK FAIL: liveinst in tree lacks start_orca_if_enabled (fork change 4)"; fail=1; }
[ -f "$IMG/.buildstamp" ] || { echo "CHECK FAIL: /.buildstamp missing from tree"; fail=1; }
grep -q '^Product=Access OS' "$IMG/.buildstamp" 2>/dev/null || { echo "CHECK FAIL: /.buildstamp does not say Product=Access OS"; fail=1; }
grep -q 'PRETTY_NAME="Access OS 45 WM Edition (Fedora Remix)"' "$IMG/usr/lib/os-release" || { echo "CHECK FAIL: os-release PRETTY_NAME is not the WM Edition"; fail=1; }
[ -f "$IMG/usr/share/doc/access-os/NOTICE" ] || { echo "CHECK FAIL: Access OS NOTICE missing"; fail=1; }
[ -x "$IMG/usr/bin/miracle-wm" ] || { echo "CHECK FAIL: miracle-wm binary missing"; fail=1; }
[ -x "$IMG/usr/bin/greetd" ] || { echo "CHECK FAIL: greetd binary missing"; fail=1; }
[ -f "$IMG/etc/greetd/config.toml" ] || { echo "CHECK FAIL: /etc/greetd/config.toml missing (config.sh WM wiring)"; fail=1; }
grep -q "waygreet" "$IMG/etc/greetd/config.toml" 2>/dev/null || { echo "CHECK FAIL: greetd config does not launch waygreet"; fail=1; }
[ -f "$IMG/etc/greetd/waygreet.toml" ] || { echo "CHECK FAIL: /etc/greetd/waygreet.toml missing"; fail=1; }
[ -f "$IMG/etc/skel/.config/miracle-wm/config.yaml" ] || { echo "CHECK FAIL: skel MiracleWM config missing (config.sh WM wiring)"; fail=1; }
grep -q "wayshell-panel" "$IMG/etc/skel/.config/miracle-wm/config.yaml" 2>/dev/null || { echo "CHECK FAIL: skel MiracleWM config does not start the wayshell panel"; fail=1; }
if grep -q "command: /usr/libexec/miracle-wm-dms-session" "$IMG/etc/skel/.config/miracle-wm/config.yaml" 2>/dev/null; then echo "CHECK FAIL: skel MiracleWM config starts the DMS shell"; fail=1; fi
[ -L "$IMG/etc/systemd/system/multi-user.target.wants/greetd.service" ] || { echo "CHECK FAIL: greetd.service not enabled"; fail=1; }
[ -x "$IMG/usr/bin/waydroid" ] || { echo "CHECK FAIL: waydroid binary missing"; fail=1; }
[ -d "$IMG/usr/share/plymouth/themes/access-os-boot" ] || { echo "CHECK FAIL: access-os-boot plymouth theme dir missing"; fail=1; }
grep -q '^Theme=access-os-boot' "$IMG/etc/plymouth/plymouthd.conf" || { echo "CHECK FAIL: plymouthd.conf does not set Theme=access-os-boot"; fail=1; }
echo "--- WM build /boot content validation (Build 8 regression fix, same as build10.sh) ---"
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
          *build-output-wm*|*/home/hatch/*)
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
echo "--- WM build Piper TTS checks (same as the main image) ---"
for p in python3-piper-tts piper-voice-en-us speech-dispatcher espeak-ng; do
  grep -qx "$p" /tmp/build-wm-pkgs.txt || { echo "CHECK FAIL: $p not installed (rpm-level)"; fail=1; }
done
[ -x "$IMG/usr/bin/piper" ] || { echo "CHECK FAIL: piper binary missing (/usr/bin/piper)"; fail=1; }
[ -x "$IMG/usr/bin/espeak-ng" ] || { echo "CHECK FAIL: espeak-ng binary missing (the fallback must stay)"; fail=1; }
voice_onnx="$IMG/usr/share/piper/voices/en_US-ryan-high.onnx"
[ -f "$voice_onnx" ] || { echo "CHECK FAIL: Piper voice en_US-ryan-high.onnx missing at the configured path"; fail=1; }
[ -f "$IMG/etc/speech-dispatcher/modules/piper.conf" ] || { echo "CHECK FAIL: speechd piper module config missing"; fail=1; }
grep -q '^DefaultModule piper' "$IMG/etc/speech-dispatcher/speechd.conf" 2>/dev/null || { echo "CHECK FAIL: speechd.conf DefaultModule is not piper"; fail=1; }
echo "STEP5B_DONE"
[ "$fail" -ne 0 ] && { echo "ABORT: checks failed, not packing"; exit 1; }
echo "ALL CHECKS PASSED"

echo "=== STEP 6: create (pack ISO) ==="
bash create-only-wm.sh > build-create-wm.log 2>&1
echo "create script exit: $?"
grep -a "CREATE EXIT" build-create-wm.log | tail -1
grep -aq "CREATE EXIT: 0" build-create-wm.log || { echo "ABORT: create failed"; exit 1; }

cd "$BASE/build-output-wm" && sha256sum AccessOS-WM.x86_64-45.iso | tee AccessOS-WM.x86_64-45.iso.sha256.v1 && ls -la AccessOS-WM.x86_64-45.iso
mkdir -p "$BASE/build-output-wm-v1" && cp AccessOS-WM.x86_64-45.iso AccessOS-WM.x86_64-45.iso.sha256.v1 "$BASE/build-output-wm-v1/" && echo "BUILD_WM_DONE"
