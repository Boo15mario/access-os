# Access OS installer — Tumbleweed edition

A custom command-line installer for Access OS (Based on openSUSE),
by Boo15mario. It installs the system this KIWI tree defines onto
a disk of your choice, from any live environment, on any x86_64
machine.

Status: **first working skeleton (2026-12-20).** Planning,
validation and dry-run are proven (see "Verification" below). A
real install has **not** been run yet — that is the next step, in
a virtual machine first.

## Why a CLI installer

The Agama audit (see the tree's BUILD-NOTES.md) found that
openSUSE's Agama installer, as shipped, never starts its screen
reader — a blind user booting the stock media gets silence — and
that Access OS's root/home disk picker question ("which disk gets
/, which disk gets /home?") cannot be expressed in Agama's UI
without forking it. This installer is the answer to both:

* **Plain text only.** Questions and answers on a terminal: no
  curses interface, nothing that depends on a graphical session,
  nothing timed. It works the same over speech (Orca, speakup,
  any terminal reader), over braille, over SSH, and on a serial
  console.
* **The picker is the flow.** You are asked which disk gets the
  system, and — when a second disk exists — whether /home goes on
  it. That is the whole storage interaction; the plan is computed
  and read back to you before anything happens.

## Install mode: zypper into a target root

The tree today builds only a live ISO; there is no raw or OEM disk
image for an installer to apply. So the installer deploys the
system the way the tree defines it:

1. It parses the tree's own KIWI description (`AccessOS.kiwi` and
   its includes) and extracts the Desktop-Live profile's
   repositories and package set — 11 repositories, 83 packages at
   the time of writing. Copied somewhere without the tree, it
   falls back to a JSON snapshot of the same data
   (`access_os_installer/data/image-definition.json`, regenerated
   by `tools/dump_data.py`).
2. It partitions the target (plain GPT partitions, XFS
   filesystems — no LVM), mounts the new root, and installs the
   package set with `zypper --root`.
3. It writes /etc/fstab, runs the tree's own `config.sh` in a
   chroot (with the KIWI variables stubbed, so the installed
   system gets exactly the live image's Access OS layer), creates
   your user, and installs the bootloader.

The step list is built by one function (`execute.steps_for_plan`)
behind which an apply-a-KIWI-disk-image mode can later slot in,
sharing the partitioning, safety and customisation code, if the
tree ever grows a disk-image type.

KIWI's `<ignore>` and `type="delete"` entries are approximated
with zypper locks added before the install (and a remove pass
after it). That is the closest zypper equivalent of KIWI's
"never install this" semantics. One ignore used to be exempted:
`wallpaper-branding-openSUSE` was the only provider of a
capability the base pattern hard-requires, so locking it made
the install unsolvable. That exemption ended 2026-12-21, when
access-os-branding 1.1 was staged providing that capability
itself; the ignore now locks like every other (solvable once
branding 1.1 is published in the OBS repo). See
`UNLOCKABLE_IGNORES` in `kiwi.py` and BUILD-NOTES.md §Installer.

## Snapshot pinning

Core Tumbleweed repositories are pinned to a snapshot at
`download.opensuse.org/history/<snapshot>/`. The floor is
**20261215**: earlier snapshots carry the CUPS 2.4.21 regression
that printed completely black pages, and the installer refuses an
older snapshot with that explanation. `--snapshot YYYYMMDD`
chooses a newer one. Packman and the vendor repositories are not
snapshotted upstream and keep their rolling URLs — a known
limitation of upstream's snapshot system, not of this installer.
The update repository also stays rolling, served from the GWDG
mirror: the history tree's own update/ is unusable (missing for
snapshot 20261215; an https -> http redirect zypper refuses for
20261219), and the update repo carries only out-of-band fixes by
design.

## Usage

Run as root from the live system (dry-run needs no root):

    installer/accessos-install --dry-run

Answer the questions, read the plan. Every question can also be
answered up front, which is how the test suite drives it:

    installer/accessos-install --dry-run \
        --system-disk sdb --home-disk sdc \
        --username boo --hostname mybox --timezone America/Chicago

Other entry points:

    installer/accessos-install --list-disks
    installer/accessos-install --disks-file tests/fake-disks.json --dry-run ...

`--disks-file` loads a made-up machine for demonstrations and
tests; it forces dry-run and can never install.

## The flow

1. Disks are listed with sizes, models, and — for any disk the
   running system is using — the mountpoints that make it
   untouchable.
2. You pick the system disk (number, or the device name).
3. If another usable disk exists, you are asked whether /home
   goes on it.
4. Hostname, user name, timezone. Defaults are printed as part of
   the question and apply only to these settings, only when you
   press Enter.
5. The full plan is printed: partitions, filesystems, the
   fstab, every repository URL, the package count —
   followed by **every command that will run, in order**,
   including the full text of the configuration script.
6. Dry-run stops there. A real run asks for your password (typed
   twice, echo off), then asks you to **type the target disk's
   name exactly** — and the /home disk's name too, if pinned.
   Anything else cancels. Only then does the first command run.

## Storage semantics

Plain GPT partitions, XFS filesystems, **no LVM** (changed
2026-12-23 at Boo15mario's direction; the Fedora edition's
installer still uses LVM — the editions differ here on purpose):

* The system disk gets a boot partition, a swap partition, and
  one root partition holding the rest of the disk, formatted
  XFS.
* A pinned /home disk gets a single partition holding the whole
  disk, formatted XFS, and /home is a real fstab entry.
* Single disk: there is no home partition at all — /home lives
  inside the root filesystem.
* **A pinned /home is never silently dropped.** If the pinned
  disk is too small to hold a home filesystem, the install is
  refused with an explanation — never quietly folded back into /.
  (The Fedora edition's Build 11 bug; the rule exists so it can
  never happen here.)
* Re-running over a disk that carries an older install still
  works: the first step on each target disk removes any volume
  groups an old LVM-based install left behind and wipes leftover
  signatures, before partitioning.

Sizing policy (defaults, all stated in the plan before you
confirm):

* Boot partition: 512 MiB EFI system partition (UEFI) or 8 MiB
  BIOS boot partition (legacy), on the system disk.
* Swap: the machine's RAM, clamped to 2–8 GiB, as its own
  partition on the system disk.
* Root takes everything else on the system disk; a pinned
  /home takes the whole home disk.
* Minimums, enforced by refusal: system disk 12 GiB, pinned
  /home disk 2 GiB.

## Safety rules

* The disk the live system is running from — and any disk with
  anything mounted from it — is refused as a target, by name,
  with the mountpoints listed. This is checked in the plan, not
  just hidden from the menu, so `--system-disk` cannot sneak past
  it.
* Read-only disks are refused. Fake machines can only dry-run.
* Nothing destructive exists before the typed confirmation in
  step 6; `--dry-run` runs no external command at all except
  `lsblk`.
* If a real install step fails, the run stops, says which step
  failed, and leaves the target mounted at /mnt/accessos for
  inspection.
* The user password travels only in the chroot process's
  environment; the installer never writes it to a file.

## Files

    accessos-install            entry point (this directory)
    access_os_installer/
      cli.py                    questions, flow, argument parsing
      disks.py                  lsblk detection, fake machines
      prompts.py                the spoken-friendly prompt helpers
      kiwi.py                   KIWI tree parsing, snapshot pinning
      plan.py                   storage plan + validation + rendering
      execute.py                plan -> command list -> execution
      customize.py              fstab + config.sh chroot + user/bootloader script
      data/image-definition.json  bundled definition snapshot
    tools/dump_data.py          regenerates the snapshot from the tree
    tests/fake-disks.json       the audit-shaped fake machine
    tests/test_plan.py          unit tests (python3 -m unittest)

Python 3 standard library only. At install time the live system
needs: sgdisk, mkfs.xfs, mkfs.vfat, zypper, rpm, dracut
(LVM tools only so the cleanup step can remove an older
LVM-based install from a target disk)
(in the target), grub2 — the standard openSUSE live toolset.

## Verification

* `python3 -m py_compile` clean on every module.
* 25 unit tests pass (`python3 -m unittest discover -s
  installer/tests`): pinned layout, fstab contents, live-disk
  refusal (as system and as /home), same-disk refusal,
  too-small pinned /home refused with the no-silent-drop message,
  single-disk layout, snapshot pinning/floor, a parse of the
  real tree (11 repos, 83 packages, 19 locks, 1 delete), and
  the step-list structure (old-VG cleanup and PV wipefs before
  partitioning/pvcreate, target directory created before the
  mount, recursive chroot binds, the make-rprivate step, the
  lazy-unmount fallback, the corrected failure message).
* `--dry-run` on a fake machine (the Agama audit's layout: 20 GiB
  live disk, 30 + 40 GiB targets): enumerates the disks, flags
  the live disk in use, prints the pinned two-VG plan and all 50
  commands, changes nothing.
* `--dry-run` on a real machine (this build VM, BIOS mode):
  real lsblk enumeration, the mounted system disk refused by name
  with its mountpoints, a read-only disk refused, a 7.5 GiB disk
  refused as too small, and a full single-disk plan computed for
  the one eligible 250 GiB disk.
* The installer copied alone to another directory (no tree)
  produces the identical plan from the bundled JSON snapshot.
* **Real installs, VM-proven (2026-12-20 test, 2026-12-21 fix
  pass and re-test)**: the Dec 20 run reached step 43 of 44
  and exposed the defects listed in BUILD-NOTES.md §Installer
  (efivars hidden by a non-recursive /sys bind, missing target
  directory, no re-run over existing LVM, a broken pinned
  update repo, two OpenH264 defects, the wallpaper lock
  conflict). After the fix pass, the Dec 21 re-test ran the
  fixed installer twice in a hermes-boo VM (Tumbleweed Live
  snapshot 20261219, 40 GiB + 30 GiB disks, UEFI): a fresh
  install and a re-run over the just-installed disks **both
  completed all 50 steps unattended, exit 0**; the NVRAM boot
  entry and grub.cfg were written by the installer itself,
  nothing was left mounted, and the installed system booted
  from its own disk to the GDM login screen with /home
  mounted from the second disk's homevg. Full record:
  BUILD-NOTES.md §Installer.
* **No-LVM layout, VM-proven (2026-12-23)**: the layout above
  replaced XFS-on-LVM with plain GPT partitions (commits
  be88d36 and ca43596 — the second fixes a step-41 failure the
  first re-proof run found: current Tumbleweed only creates
  the `wheel` group via the system-group-wheel package, which
  is not in the package set, so the chroot now creates the
  group when absent). 29 unit tests pass. Both layouts were
  then installed unattended in the hermes-boo VM (same
  Tumbleweed Live snapshot 20261219, UEFI, tree at ffbfa94):
  a two-disk install (40 GiB + 30 GiB) completed all 42 steps,
  exit 0 — lsblk/blkid show vda1 vfat ESP, vda2 swap, vda3 XFS
  root, vdb1 XFS home; `pvs`/`vgs`/`lvs` are empty and
  /dev/mapper holds only `control`; the fstab references those
  partitions by UUID; and the installed system booted from its
  own disk to the GDM greeter (guest agent: / = XFS on
  /dev/vda3, /home = XFS on /dev/vdb1). A single-disk install
  (one 40 GiB disk) likewise completed all steps, exit 0 —
  fstab has no /home entry, /home is a directory in /, and it
  booted to the GDM greeter with / = XFS on /dev/vda3. One
  earlier attempt at this re-proof aborted at the package
  step because the OBS repo was mid-republish
  (firmware-manager-notify missing from the medium); the tree
  was unchanged and the re-run against the settled repo
  passed.

Not yet proven: a real install on physical hardware (the VM
test is UEFI/KVM; Secure Boot on real firmware and the
BIOS-boot path are still untested).

## Open decisions

* **Shipping on the ISO**: root-overlay files vs an OBS package.
  Until then the installer is run from the tree (or a copy of this
  directory).
* **Live-profile packages ride along**: the Desktop-Live closure
  includes live-image packages (`dracut-kiwi-live`,
  `glibc-locale`). Harmless on an installed system; a future
  Disk profile in the tree would trim them.
* **Secure Boot**: the chroot prefers `shim-install` when present
  and falls back to `grub2-install`; the shim path is untested on
  real hardware.
* **Sudo**: the created user is in `wheel`, with a sudoers
  drop-in granting `%wheel` — openSUSE's stock sudo policy is
  root-password-based, so this is a deliberate Access OS choice,
  recorded here.
* **Arcade profile**: `--profile` exists; the tree has no Arcade
  profile yet to point it at.
