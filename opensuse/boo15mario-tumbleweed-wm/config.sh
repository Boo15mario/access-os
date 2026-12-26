#!/bin/bash
set -euo pipefail
[ ! -f /.kconfig ] || . /.kconfig
[ ! -f /.profile ] || . /.profile
# Modern kernel RPMs expose /boot/vmlinuz-* as links into /usr/lib/modules.
# A separate boot partition needs a regular kernel file, not that broken link.
for kernel in /usr/lib/modules/*/vmlinuz; do
    test -f "$kernel"
    version=${kernel#/usr/lib/modules/}
    version=${version%/vmlinuz}
    dest=/boot/vmlinuz-$version
    if [ -L "$dest" ]; then rm "$dest"; fi
    install -m 0644 "$kernel" "$dest"
done
systemctl enable greetd.service sshd.service wicked.service
systemctl set-default graphical.target
passwd -l root
useradd -m -s /bin/bash wmtest
usermod -p '$6$f2/LuE68JKodZaW5$9KLGGDPT0xeczQrj8dxXgvhbZd6hUuyowXcwZeVMlHUrx3zCwcrmWYEW7oNgKWzQIqLQSX3blLz7gSNnt6ZzZ/' wmtest
cmp /usr/etc/skel/.config/miracle-wm/config.yaml /home/wmtest/.config/miracle-wm/config.yaml
install -d -m 700 /root/.ssh
printf '%s
' 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICerBm2HmYRdGQGK/1N/p0pmoB3VjOOdocDXaq+SLUhf hermes@hermes-boo' > /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
install -d /etc/ssh/sshd_config.d
printf '%s
' 'PermitRootLogin prohibit-password' 'PasswordAuthentication no' > /etc/ssh/sshd_config.d/90-smoke-test.conf
install -d /etc/sysconfig/network
printf '%s
' 'BOOTPROTO=dhcp' 'STARTMODE=auto' > /etc/sysconfig/network/ifcfg-eth0
printf '%s
' 'wm-image-smoke' > /etc/hostname
install -d /home/wmtest/.config/waysounds /home/wmtest/.config/speech-dispatcher
printf '%s
' '{"sounds":{"window_open":"true","window_close":"true","workspace_switch":"true","window_focus":"true"}}' > /home/wmtest/.config/waysounds/config.json
printf '%s
' 'DefaultModule dummy' > /home/wmtest/.config/speech-dispatcher/speechd.conf
chown -R wmtest:users /home/wmtest/.config
install -d /var/lib/greeter/.config/speech-dispatcher
printf '%s
' 'DefaultModule dummy' > /var/lib/greeter/.config/speech-dispatcher/speechd.conf
chown -R greeter:greeter /var/lib/greeter/.config
rpm -q miracle-wm wayshell waynotify wayosd access-os-waylock xdg-chooser wayvol procwatch wayclip waytray waysounds waygreet greetd-branding-access-os access-os-config-wm
rm -f /etc/machine-id /var/lib/systemd/random-seed
: > /etc/machine-id
