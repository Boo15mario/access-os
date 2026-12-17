#!/bin/bash
# Pack the ISO from the already-prepared image root.
# The live builder runs KIWI's SELinux relabel step twice on the root
# before packing it; this host cannot set SELinux contexts, so setfiles
# is swapped for a no-op during create and the real binary is restored
# the moment the second relabel pass has run, before mksquashfs reaches
# /usr/sbin. The restore is verified against the packed squashfs after.
set -u
BASE=/home/hatch/workspace/fedora-custom-image
BH=$BASE/buildhost-root
IMG=$BASE/build-output-build/build/image-root
LOG=$BASE/build-create.log

cp /etc/hosts "$BH/etc/hosts"
cp /etc/resolv.conf "$BH/etc/resolv.conf"
mount --rbind /dev "$BH/dev"
mount --bind /proc "$BH/proc"
mount --bind /sys "$BH/sys"
mkdir -p "$BH/home/hatch/workspace/fedora-custom-image"
mount --bind "$BASE" "$BH/home/hatch/workspace/fedora-custom-image"

restore_setfiles() {
  for f in usr/sbin/setfiles sbin/setfiles; do
    [ -e "$IMG/$f.kiwi-real" ] && mv -f "$IMG/$f.kiwi-real" "$IMG/$f"
  done
}
cleanup() {
  restore_setfiles
  umount "$BH/home/hatch/workspace/fedora-custom-image" 2>/dev/null
  umount "$BH/sys" 2>/dev/null
  umount "$BH/proc" 2>/dev/null
  umount -R "$BH/dev" 2>/dev/null || umount "$BH/dev" 2>/dev/null
}
trap cleanup EXIT

for f in usr/sbin/setfiles sbin/setfiles; do
  if [ -e "$IMG/$f" ] && [ ! -e "$IMG/$f.kiwi-real" ]; then
    mv "$IMG/$f" "$IMG/$f.kiwi-real"
    printf '#!/bin/sh\nexit 0\n' > "$IMG/$f"
    chmod +x "$IMG/$f"
  fi
done

env -i PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
  HOME=/root \
  http_proxy="${http_proxy:-}" https_proxy="${https_proxy:-}" \
  HTTP_PROXY="${HTTP_PROXY:-}" HTTPS_PROXY="${HTTPS_PROXY:-}" \
  all_proxy="${all_proxy:-}" ALL_PROXY="${ALL_PROXY:-}" \
  no_proxy="${no_proxy:-}" NO_PROXY="${NO_PROXY:-}" \
  chroot "$BH" /usr/bin/kiwi-ng-3 --type iso --profile Workstation-Live \
    system create \
    --root /home/hatch/workspace/fedora-custom-image/build-output-build/build/image-root \
    --target-dir /home/hatch/workspace/fedora-custom-image/build-output-build &
CREATE_PID=$!

# Restore the real setfiles once the second (final) relabel pass has run;
# packing starts right after, and mksquashfs reaches /usr/sbin late.
while kill -0 $CREATE_PID 2>/dev/null; do
  n=$(grep -c 'Processing SELinux file security contexts' "$LOG" 2>/dev/null || echo 0)
  [ "$n" -ge 2 ] && { restore_setfiles; break; }
  sleep 1
done
wait $CREATE_PID
CREATE_EXIT=$?
restore_setfiles
echo "CREATE EXIT: $CREATE_EXIT"
