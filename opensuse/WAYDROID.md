# Waydroid on Access OS (Tumbleweed edition) — optional component

Waydroid runs Android apps in a container on your Access OS system.
It is **optional and off by default**: a standard Access OS install
does not include it, and nothing about the default system changes
until you follow the steps below.

You need:

- Access OS (Tumbleweed edition) installed and updated, signed in to
  the normal GNOME (Wayland) desktop.
- About 4 GB of free disk space (the Android system images are
  about 1 GB of downloads, and the installed container takes
  roughly 2.5 GB).
- An internet connection for the first setup.
- About 15 minutes, plus one reboot.

## Step 1 — Install the packages

The Access OS repository is already configured on your system, so
this is one command. Open a terminal and run:

    sudo zypper install waydroid minder-kmp

What you get:

- `waydroid` — the container software itself (Access OS's own
  package, version 1.6.3).
- `minder-kmp` — a small kernel driver called minder. Android needs
  a driver named Binder to talk between its processes; the stock
  openSUSE kernel does not include one, and minder provides it.
  The package automatically picks the build that matches your
  kernel (`minder-kmp-default` for the normal kernel,
  `minder-kmp-longterm` for the longterm kernel). If the matching
  driver build needs a newer kernel than the one you are running,
  zypper installs that kernel in the same run, so the pair always
  arrives together — one more reason for the reboot in step 3.

## Step 2 — If you use Secure Boot, enroll the signing key (one time)

Skip this step entirely if Secure Boot is off. To check, run:

    mokutil --sb-state

If it says "SecureBoot disabled", go to step 3.

If Secure Boot is enabled, the minder driver is signed with an
OBS project key (the signature on the driver reads "Emulators OBS
Project" today; once the driver package moves into the Access OS
project it will be the Access OS project key), and your firmware
does not trust that key yet. You enroll it once.

One honest gap, stated plainly: the driver package does **not**
currently include a copy of that certificate, so there is no key
file waiting in `/etc/uefi/certs/` the way there is for openSUSE's
own drivers. Until Access OS ships the certificate with the
component, get it from the project's page on build.opensuse.org
(the project's signing certificate), save it as a `.crt` file,
and then:

1. Import it (replace the file name with the one you saved):

       sudo mokutil --import <the-file>.crt

2. Mokutil asks you to set a one-time password. Choose something
   short that you can type once at the next boot; you will not
   need it again afterwards.

3. Reboot the computer.

4. Before the system starts, a blue screen titled "Shim UEFI key
   management" appears. This screen is part of the firmware: it
   has **no speech and no magnification**, and it is driven with
   the keyboard only. If you cannot see it, this is the one step
   where a sighted helper is genuinely useful. Press any key
   within 10 seconds to continue, then choose, in order:
   - "Enroll MOK" (arrow keys, then Enter)
   - "Continue"
   - "Yes" (this asks "Enroll the key(s)?")
   - Type the one-time password from step 2, then Enter
   - "Reboot"

That is the whole enrollment. You never have to do it again for
this key, including after kernel updates. If you cannot get the
certificate file, leave Secure Boot's step for later — Waydroid
will not load its driver with Secure Boot on until the key is
enrolled, but the rest of the setup can be done first and this
step finished whenever the certificate is at hand.

## Step 3 — Reboot

Reboot once so the driver is loaded cleanly from the start:

    sudo reboot

After the reboot you can confirm the driver is there:

    lsmod | grep minder
    ls -la /dev/binder

The first should list the `minder` module (it loads automatically
at boot), and the second should show `/dev/binder` as a link —
that link is what Android's software looks for. If the module is
missing, run `sudo modprobe binder_linux` and check again; if it
still fails and you recently updated the kernel, see "When a
kernel update gets ahead of the driver" below.

## Step 4 — Extra step for the longterm kernel only

Skip this if you run the normal kernel (`uname -r` ends in
"default"). The longterm kernel ships with a feature called PSI
turned off, and Android's memory manager needs it on.

1. Open the boot loader settings:

       sudo nano /etc/default/grub

2. Find the line starting `GRUB_CMDLINE_LINUX_DEFAULT` and add
   `psi=1` inside the quotes, separated from the other words by a
   space.

3. Save, then rebuild the boot configuration and reboot:

       sudo grub2-mkconfig -o /boot/grub2/grub.cfg
       sudo reboot

## Step 5 — First-time Android setup

This downloads the Android system images (about 1 GB of
downloads) and prepares the container. It asks one question —
which flavour:

- **VANILLA** — plain LineageOS Android, no Google apps. This is
  the default; just press Enter.
- **GAPPS** — includes Google apps and the Play Store.

Run:

    sudo waydroid init

Then start the container service:

    sudo systemctl enable --now waydroid-container

## Step 6 — Start Android

From the GNOME app grid, open **Waydroid**. The first start takes
a little while; the Android desktop then appears in a window. To
start it from a terminal instead:

    waydroid session start
    waydroid show-full-ui

To check what state things are in at any time:

    waydroid status

"Session: RUNNING" and "Container: RUNNING" mean Android is up.

A note about accessibility: Orca reads the Access OS desktop, but
it cannot read inside the Android window — the host sees Android
as one rendered surface. Android has its own screen reader,
TalkBack, but the standard VANILLA and GAPPS images do not turn it
on, and setting it up inside Android is a separate project that
Access OS has not finished yet. This page will be updated when
that changes.

## When a kernel update gets ahead of the driver

Tumbleweed updates its kernel often. The minder driver package is
rebuilt for each new kernel, but the rebuild can lag the kernel
update — for the 7.3.10 kernel in December 2026 the lag was under
a day, but a few days is possible. If Waydroid suddenly stops
after a system update — typically the `minder` module no longer
loads — this is almost certainly why. Nothing is broken and your
Android data is intact. You have two options:

- **Wait.** The matching driver build normally appears within a
  few days at most; a normal `zypper dup` then fixes it, and
  zypper will not install a driver build without its matching
  kernel (or the other way round) in the first place.
- **Boot the previous kernel.** Tumbleweed keeps the previous
  kernel installed. At the boot menu choose "Advanced options for
  Access OS" and then the entry with the older kernel version.
  The matching driver is still installed for that kernel, and
  Waydroid works there. (For the same reason, do not remove old
  kernels by hand if you use Waydroid.)

## Removing Waydroid

    sudo zypper remove waydroid minder-kmp
    sudo rm -rf /var/lib/waydroid

The second command deletes the Android container and its data;
leave it out if you might reinstall later.
