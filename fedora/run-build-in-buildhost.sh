#!/bin/bash
# Run Boo15mario's Fedora 45 KIWI build inside the Fedora 45 build-host root on
# this machine, so host-side and in-image package tools are the real Fedora
# dnf5/KIWI stack. Two phases (prepare, then create): KIWI's --ca-cert
# plants this sandbox's egress-proxy CA into the image right after
# bootstrap so the in-image dnf5 can verify the proxy's TLS during the
# system install; the CA is stripped again before the ISO is packed.
set -u
BASE=/home/hatch/workspace/fedora-custom-image
BH=$BASE/buildhost-root
IMG=$BASE/build-output-build/build/image-root

# --- Build-root fixups (idempotent) ---
cp /etc/hosts "$BH/etc/hosts"
cp /etc/resolv.conf "$BH/etc/resolv.conf"
printf 'iso:\n  media_tag_tool: isomd5sum\n' > "$BH/etc/kiwi.yml"
cp /usr/local/share/ca-certificates/hatch-egress-ca.crt \
   "$BH/etc/pki/ca-trust/source/anchors/" 2>/dev/null || true
mkdir -p "$BH/usr/share/distribution-gpg-keys/rpmfusion"
cp /usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-free-fedora-45 \
   /usr/share/distribution-gpg-keys/rpmfusion/RPM-GPG-KEY-rpmfusion-nonfree-fedora-45 \
   "$BH/usr/share/distribution-gpg-keys/rpmfusion/" 2>/dev/null || true
# Host dnf wrote the build root's rpmdb under home/hatch/.rpmdb (this host's
# rpm %_dbpath); Fedora tools expect it in /usr/lib/sysimage/rpm.
if [ ! -f "$BH/usr/lib/sysimage/rpm/rpmdb.sqlite" ]; then
  rm -rf "$BH/usr/lib/sysimage/rpm"
  mkdir -p "$BH/usr/lib/sysimage/rpm"
  cp -a "$BH/home/hatch/.rpmdb/." "$BH/usr/lib/sysimage/rpm/"
fi
# /dev bind shim: this sandbox refuses a plain --bind of /dev, allows --rbind.
mkdir -p "$BH/usr/local/bin"
cat > "$BH/usr/local/bin/mount" <<'SHIM'
#!/bin/bash
args=("$@")
for i in "${!args[@]}"; do
  if [ "${args[$i]}" = "--bind" ] && [ "${args[$((i+1))]}" = "/dev" ]; then
    args[$i]="--rbind"
  fi
done
exec /usr/bin/mount "${args[@]}"
SHIM
chmod +x "$BH/usr/local/bin/mount"

mount --rbind /dev "$BH/dev"
mount --bind /proc "$BH/proc"
mount --bind /sys "$BH/sys"
mkdir -p "$BH/home/hatch/workspace/fedora-custom-image"
mount --bind "$BASE" "$BH/home/hatch/workspace/fedora-custom-image"
cleanup() {
  umount "$BH/home/hatch/workspace/fedora-custom-image" 2>/dev/null
  umount "$BH/sys" 2>/dev/null
  umount "$BH/proc" 2>/dev/null
  umount -R "$BH/dev" 2>/dev/null || umount "$BH/dev" 2>/dev/null
}
trap cleanup EXIT

chroot "$BH" /usr/bin/update-ca-trust extract >/dev/null 2>&1 || true

KIWI_ENV() {
  env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    HOME=/root \
    http_proxy="${http_proxy:-}" https_proxy="${https_proxy:-}" \
    HTTP_PROXY="${HTTP_PROXY:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" \
    all_proxy="${all_proxy:-}" ALL_PROXY="${ALL_PROXY:-}" \
    no_proxy="${no_proxy:-}" NO_PROXY="${NO_PROXY:-}" \
    chroot "$BH" /usr/bin/kiwi-ng-3 --type iso --profile Workstation-Live \
      --kiwi-file Fedora.kiwi \
      "$@"
}

rm -rf "$BASE/build-output-build"

# --- Phase 1: prepare (bootstrap + install + configure) ---
KIWI_ENV system prepare \
  --description /home/hatch/workspace/fedora-custom-image/boo15mario-fedora \
  --root /home/hatch/workspace/fedora-custom-image/build-output-build/build/image-root \
  --set-type-attr=application_id=AccessOS-Workstation-Live-45 \
  --set-type-attr=volid=AccessOS-WS-Live-45 \
  --ca-cert /etc/pki/ca-trust/source/anchors/hatch-egress-ca.crt \
  --ca-target-distribution redhat
PREP_EXIT=$?
echo "PREPARE EXIT: $PREP_EXIT"
[ $PREP_EXIT -ne 0 ] && exit $PREP_EXIT

# --- Strip the build-only CA from the prepared image root ---
rm -f "$IMG/etc/pki/ca-trust/source/anchors/hatch-egress-ca.crt"
mount --rbind /dev "$IMG/dev"
mount --bind /proc "$IMG/proc"
chroot "$IMG" /usr/bin/update-ca-trust extract >/dev/null 2>&1 || true
umount "$IMG/proc" 2>/dev/null
umount -R "$IMG/dev" 2>/dev/null || umount "$IMG/dev" 2>/dev/null
echo "CA STRIPPED: $(ls "$IMG/etc/pki/ca-trust/source/anchors/" 2>/dev/null | grep -c hatch) hatch anchors left"

# --- Phase 2: create (pack the ISO) ---
KIWI_ENV system create \
  --root /home/hatch/workspace/fedora-custom-image/build-output-build/build/image-root \
  --target-dir /home/hatch/workspace/fedora-custom-image/build-output-build
echo "CREATE EXIT: $?"
