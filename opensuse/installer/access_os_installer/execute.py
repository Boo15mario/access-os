"""Turning a plan into commands, and running them.

The whole install is a list of :class:`Step` objects built from the
plan before anything runs.  ``--dry-run`` prints that list (plus the
files that will be written) and stops; a real run executes the same
list in the same order.  There is one source of truth for "what
will happen", and it is this list.

Install mode: zypper into a mounted target root.  The KIWI tree
today builds only a live ISO — there is no raw or OEM disk image
for an apply-the-image mode to deploy — so the installer lays the
tree's own package set into the target with ``zypper --root``,
from the tree's own repositories (snapshot-pinned).  The step list
is built behind :func:`steps_for_plan`, and an image-applying mode
would slot in as a second builder feeding the same executor; the
partitioning, safety and customisation steps are shared.
"""

from __future__ import annotations

import os
import shlex
import subprocess
from dataclasses import dataclass, field

from . import customize
from .plan import Plan

MIB = 1024 ** 2
DEFAULT_TARGET = "/mnt/accessos"


@dataclass
class Step:
    title: str
    argv: list = None               # command to run, or None
    write_path: str = None          # file to write before running
    write_content: str = None       # its content
    copy_from: str = None           # or: copy this file to write_path
    env: dict = None                # extra environment for argv
    optional: bool = False          # failure does not stop the run
    action: str = None              # special executor action, e.g.
                                    # "fstab"


def _sgdisk_args(plan: Plan, disk) -> list:
    argv = ["sgdisk", "--zap-all"]
    for part in plan.partitions:
        if part.disk is not disk:
            continue
        if part.size is None:
            argv += ["-n", "%d:0:0" % part.number]
        else:
            argv += ["-n", "%d:0:+%dMiB" % (part.number,
                                            part.size // MIB)]
        argv += ["-t", "%d:%s" % (part.number, part.type_code),
                 "-c", "%d:%s" % (part.number, part.label)]
    argv.append(disk.path)
    return argv


def _lvcreate(vg: str, name: str, size) -> list:
    if size is None:
        return ["lvcreate", "-y", "-l", "100%FREE", "-n", name, vg]
    return ["lvcreate", "-y", "-L", "%dB" % size, "-n", name, vg]


def _lvm_cleanup_argv(disk) -> list:
    """Shell that removes any volume groups living on ``disk`` and
    wipes leftover signatures from the disk and its partitions.

    sgdisk --zap-all clears the partition table but not the LVM
    metadata inside old partitions, and an old VG stays active in
    the kernel until it is removed — so re-running the installer
    over a disk that already carries an install failed at pvcreate
    ("Can't initialize physical volume ... of volume group ...
    without -ff"; Dec 20 VM test).  This step runs first, once per
    target disk, and is deliberately best-effort: every command may
    fail (a blank disk has nothing to clean) and the script always
    exits 0.  It touches only the named disk and the VGs whose PVs
    sit on it — and it is only ever built for disks the plan has
    already refused to share with the running system.
    """
    script = "\n".join([
        "disk=%s" % disk.path,
        "parts=$(lsblk -ln -o PATH \"$disk\" 2>/dev/null)",
        "[ -n \"$parts\" ] || exit 0",
        "for part in $parts; do",
        "  swapoff \"$part\" 2>/dev/null || true",
        "done",
        "vgs=$(pvs --noheadings -o vg_name $parts 2>/dev/null"
        " | tr -d ' ' | sort -u)",
        "for vg in $vgs; do",
        "  [ -n \"$vg\" ] || continue",
        "  vgchange -an \"$vg\" 2>/dev/null || true",
        "  vgremove -ff -y \"$vg\" 2>/dev/null || true",
        "done",
        "for part in $parts; do",
        "  wipefs -a \"$part\" 2>/dev/null || true",
        "done",
        "true",
    ])
    return ["/bin/bash", "-c", script]


def steps_for_plan(plan: Plan, target: str = DEFAULT_TARGET,
                   config_sh: str = None,
                   user_password: str = None) -> list:
    steps = []
    add = steps.append

    disks = [plan.system_disk]
    if plan.home_disk is not None:
        disks.append(plan.home_disk)
    for disk in disks:
        add(Step("Remove any old volume groups on %s" % disk.path,
                 argv=_lvm_cleanup_argv(disk)))
    for disk in disks:
        add(Step("Erase and partition %s" % disk.path,
                 argv=_sgdisk_args(plan, disk)))
    add(Step("Wait for the new partitions to settle",
             argv=["udevadm", "settle"], optional=True))

    for vg, pv in plan.vgs.items():
        add(Step("Wipe leftover signatures on %s" % pv,
                 argv=["wipefs", "-a", pv]))
        add(Step("Create physical volume %s" % pv,
                 argv=["pvcreate", "-y", pv]))
        add(Step("Create volume group %s" % vg,
                 argv=["vgcreate", vg, pv]))
    for lv in plan.lvs:
        add(Step("Create logical volume %s/%s" % (lv.vg, lv.name),
                 argv=_lvcreate(lv.vg, lv.name, lv.size)))
    for lv in plan.lvs:
        if lv.fs == "xfs":
            add(Step("Make XFS filesystem on %s" % lv.device,
                     argv=["mkfs.xfs", "-f", "-L", lv.name, lv.device]))
        elif lv.fs == "swap":
            add(Step("Make swap area on %s" % lv.device,
                     argv=["mkswap", "-L", "swap", lv.device]))
    esp = plan.esp_partition()
    if esp is not None:
        add(Step("Make EFI system partition filesystem",
                 argv=["mkfs.vfat", "-F", "32", "-n", "EFI", esp.device]))

    root_lv = plan.lv("/")
    home_lv = plan.lv("/home")
    add(Step("Create the target directory %s" % target,
             argv=["mkdir", "-p", target]))
    add(Step("Mount the new root filesystem",
             argv=["mount", root_lv.device, target]))
    add(Step("Create mount points in the new system",
             argv=["mkdir", "-p",
                   os.path.join(target, "home"),
                   os.path.join(target, "boot/efi")]))
    add(Step("Mount the new /home filesystem",
             argv=["mount", home_lv.device,
                   os.path.join(target, "home")]))
    if esp is not None:
        add(Step("Mount the EFI system partition",
                 argv=["mount", esp.device,
                       os.path.join(target, "boot/efi")]))

    add(Step("Copy the live system's resolver configuration",
             write_path=os.path.join(target, "etc/resolv.conf"),
             copy_from="/etc/resolv.conf"))

    zypper = ["zypper", "--non-interactive", "--root", target]
    for repo in plan.repos:
        for key in repo.signing_keys:
            add(Step("Import signing key for %s" % repo.alias,
                     argv=["rpm", "--root", target, "--import", key],
                     optional=True))
    for repo in plan.repos:
        argv = zypper + ["addrepo"]
        if repo.priority:
            argv += ["--priority", str(repo.priority)]
        argv += [repo.url, repo.alias]
        add(Step("Add repository %s" % repo.alias, argv=argv))
    add(Step("Refresh repositories",
             argv=["zypper", "--non-interactive",
                   "--gpg-auto-import-keys", "--root", target,
                   "refresh"]))
    if plan.definition.locks:
        add(Step("Lock out the KIWI ignore/delete packages",
                 argv=zypper + ["addlock"] + plan.definition.locks))
    add(Step("Install the Access OS package set (%d packages)"
             % len(plan.definition.packages),
             argv=zypper + ["install"] + plan.definition.packages))
    if plan.definition.deletes:
        add(Step("Remove anything the delete list names",
                 argv=zypper + ["remove"] + plan.definition.deletes,
                 optional=True))

    add(Step("Write /etc/fstab", action="fstab"))

    # Recursive binds, not plain --bind: a plain bind of /sys does
    # not propagate submounts — in particular the efivarfs mount at
    # /sys/firmware/efi/efivars — and without efivars the chroot's
    # shim-install cannot write the UEFI boot entry and
    # grub2-mkconfig never runs (the Dec 20 VM test died at
    # exactly that step, 43 of 44).  --rbind carries every
    # submount along: efivars, /dev/pts, /dev/shm, and the rest.
    for name in ("dev", "proc", "sys", "run"):
        add(Step("Bind-mount /%s into the new system" % name,
                 argv=["mount", "--rbind", "/" + name,
                       os.path.join(target, name)]))
    # Mount-propagation safety: live systems mount / as shared,
    # so the rbind clones above share propagation with the live
    # mounts — an unmount under the target (above all the final
    # cleanup unmount) can propagate back and unmount the live
    # system's own /dev/pts, /run/user/<uid>, ... (the Dec 21 VM
    # re-test lost the guest's devpts exactly that way during a
    # manual recovery unmount).  Making the whole target tree
    # rprivate right after the binds keeps every later mount and
    # unmount inside the target, where it belongs.
    add(Step("Keep the target's mounts private to the target",
             argv=["mount", "--make-rprivate", target]))
    if config_sh:
        add(Step("Copy the tree's config.sh into the new system",
                 write_path=os.path.join(
                     target, "tmp/access-os-config.sh"),
                 copy_from=config_sh))
    script = customize.customize_script(plan, config_sh)
    add(Step("Configure the new system (users, identity, bootloader)",
             write_path=os.path.join(
                 target, "tmp/access-os-customize.sh"),
             write_content=script,
             argv=["chroot", target, "/bin/bash",
                   "/tmp/access-os-customize.sh"],
             env={"ACCESSOS_USER_PASSWORD": user_password or ""}))
    # Unmount, with a lazy fallback: the recursive bind of /run
    # clones the live session's /run/user/<uid> mount into the
    # target, and logind keeps that clone busy, so a plain
    # umount -R fails on it ("target is busy") and leaves the
    # whole target tree mounted — which then makes the disks
    # look "in use" to any later run (found by the Dec 21 VM
    # re-test, run 1).  A lazy unmount detaches the tree from
    # the namespace regardless; the busy clone is released when
    # the session ends.  The live system's own /run is a
    # separate mount and is not touched.
    add(Step("Unmount the new system",
             argv=["/bin/bash", "-c",
                   "umount -R %s || umount -R -l %s"
                   % (shlex.quote(target), shlex.quote(target))],
             optional=True))
    return steps


def render_steps(steps: list) -> str:
    out = []
    for index, step in enumerate(steps, start=1):
        out.append("%d. %s" % (index, step.title))
        if step.write_path:
            if step.copy_from:
                out.append("     copy %s -> %s"
                           % (step.copy_from, step.write_path))
            elif step.write_content is not None:
                out.append("     write %s:" % step.write_path)
                for line in step.write_content.splitlines():
                    out.append("       " + line)
        if step.action == "fstab":
            out.append("     (UUIDs are read with blkid and written "
                       "at this point)")
        if step.argv:
            env = ""
            if step.env:
                env = "(with the user password in the environment) "
            out.append("     %s%s" % (env, shlex.join(step.argv)))
        if step.optional:
            out.append("     (a failure here does not stop the "
                       "install)")
    return "\n".join(out)


def _uuids_for(plan: Plan) -> dict:
    devices = [lv.device for lv in plan.lvs]
    esp = plan.esp_partition()
    if esp is not None:
        devices.append(esp.device)
    uuids = {}
    for device in devices:
        out = subprocess.run(
            ["blkid", "-s", "UUID", "-o", "value", device],
            capture_output=True, text=True)
        value = out.stdout.strip()
        if value:
            uuids[device] = value
    return uuids


def run_steps(steps: list, plan: Plan, target: str) -> None:
    """Execute the step list.  Stops at the first failed step
    (unless the step is marked optional); whatever is mounted at
    that point is left as it stands so the failure can be
    inspected."""
    for index, step in enumerate(steps, start=1):
        print("Step %d of %d: %s" % (index, len(steps), step.title),
              flush=True)
        try:
            if step.action == "fstab":
                text = customize.fstab_text(plan, _uuids_for(plan))
                path = os.path.join(target, "etc/fstab")
                with open(path, "w") as fh:
                    fh.write(text)
            if step.write_path:
                os.makedirs(os.path.dirname(step.write_path),
                            exist_ok=True)
                if step.copy_from:
                    with open(step.copy_from, "rb") as src, \
                            open(step.write_path, "wb") as dst:
                        dst.write(src.read())
                elif step.write_content is not None:
                    with open(step.write_path, "w") as fh:
                        fh.write(step.write_content)
                if step.write_path.endswith(".sh"):
                    os.chmod(step.write_path, 0o755)
            if step.argv:
                env = dict(os.environ)
                if step.env:
                    env.update(step.env)
                subprocess.run(step.argv, check=True, env=env)
        except (subprocess.CalledProcessError, OSError) as exc:
            if step.optional:
                print("  (optional step failed, continuing: %s)" % exc)
                continue
            raise RuntimeError(
                "Step %d failed: %s\nThe install stopped at this "
                "step and nothing has been booted into.  If the "
                "new system was already mounted, it is left mounted "
                "at %s so the failure can be inspected; "
                "re-running the installer starts over from "
                "partitioning." % (index, step.title, target))
