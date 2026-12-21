"""The storage plan: what will be built on the target disks.

Semantics carried over from the Access OS Fedora edition (the
anaconda fork), unchanged:

* XFS on LVM everywhere: / and /home are XFS logical volumes.
* The system disk gets volume group ``rootvg`` holding the root
  and swap logical volumes.
* When the user pins /home to a second disk, that disk gets its
  own volume group ``homevg`` holding only the home logical
  volume, and /home is a real entry in /etc/fstab — a separate
  filesystem, never a directory on /.
* A pinned /home is never silently dropped.  The Fedora edition
  learned this the hard way (Build 11: a pinned /home vanished
  when the home disk was under an inherited 50 GiB size gate).
  Here, if a pinned home disk cannot hold a home filesystem the
  plan is *refused*, loudly, and nothing is installed — the
  installer never falls back to folding /home into / behind the
  user's back.

Sizing policy (constants below, all overridable in the prompts):

* EFI system partition: 512 MiB (UEFI) or an 8 MiB BIOS boot
  partition (legacy boot), on the system disk.
* swap: the machine's RAM size, clamped to [2 GiB, 8 GiB].
* Pinned /home: root takes the whole system VG (after swap);
  home takes the whole home VG.
* Single disk: root and home share rootvg — root gets half of
  what remains after swap (at least 20 GiB when the disk allows),
  home gets the rest.  A warning is attached when the disk is
  small enough that either side ends up cramped.
"""

from __future__ import annotations

from dataclasses import dataclass, field

from .disks import Disk, human_size
from .kiwi import ImageDefinition, MIN_SNAPSHOT, pinned_repos

GIB = 1024 ** 3
MIB = 1024 ** 2
PE = 4 * MIB                      # LVM physical extent: sizes round to it

ESP_BYTES = 512 * MIB
BIOS_BOOT_BYTES = 8 * MIB
MIN_SYSTEM_DISK = 12 * GIB        # below this, refuse outright
MIN_HOME_DISK = 2 * GIB           # a pinned /home smaller than this
                                  # is refused, never silently dropped
SWAP_MIN = 2 * GIB
SWAP_MAX = 8 * GIB
ROOT_MIN_SINGLE = 20 * GIB        # single-disk root target minimum

ROOT_VG = "rootvg"
HOME_VG = "homevg"


class PlanError(Exception):
    """The requested layout cannot be built.  Raised before anything
    is touched; the message is written for the user, not a log."""


def _floor_pe(size: int) -> int:
    return max(PE, (size // PE) * PE)


def default_swap_bytes(mem_bytes: int) -> int:
    if mem_bytes <= 0:
        return SWAP_MIN
    return _floor_pe(min(max(mem_bytes, SWAP_MIN), SWAP_MAX))


@dataclass
class Partition:
    disk: Disk
    number: int
    size: int                       # bytes; None = rest of the disk
    type_code: str                  # sgdisk type code
    role: str                       # "esp" | "biosboot" | "pv"
    label: str

    @property
    def device(self) -> str:
        sep = "p" if self.disk.name[-1].isdigit() else ""
        return "%s%s%d" % (self.disk.path, sep, self.number)


@dataclass
class LogicalVolume:
    vg: str
    name: str
    size: int                       # bytes; None = 100%FREE of the VG
    fs: str                         # "xfs" | "swap"
    mountpoint: str = None          # "/" | "/home" | None

    @property
    def device(self) -> str:
        return "/dev/mapper/%s-%s" % (self.vg, self.name)


@dataclass
class Settings:
    hostname: str = "accessos"
    username: str = ""
    timezone: str = "UTC"
    locale: str = "en_US.UTF-8"
    keytable: str = "us"


@dataclass
class Plan:
    firmware: str                   # "efi" | "bios"
    system_disk: Disk
    home_disk: Disk = None          # None = /home lives in rootvg
    partitions: list = field(default_factory=list)
    vgs: dict = field(default_factory=dict)   # vg name -> PV device
    lvs: list = field(default_factory=list)
    settings: Settings = field(default_factory=Settings)
    snapshot: str = ""
    repos: list = field(default_factory=list)
    definition: ImageDefinition = None
    warnings: list = field(default_factory=list)

    # -- lookups used by the executor and the renderer -------------
    def lv(self, mountpoint: str):
        for lv in self.lvs:
            if lv.mountpoint == mountpoint:
                return lv
        return None

    def esp_partition(self):
        for part in self.partitions:
            if part.role == "esp":
                return part
        return None

    def fstab_lines(self, uuids: dict = None) -> list:
        """The /etc/fstab the installed system will carry.  With a
        uuids mapping (device path -> UUID, collected after the
        filesystems are made) entries are written by UUID; without
        one (plan preview) device paths are shown."""
        uuids = uuids or {}

        def ident(device):
            return "UUID=" + uuids[device] if device in uuids else device

        lines = []
        root = self.lv("/")
        lines.append("%s / xfs defaults 0 1" % ident(root.device))
        home = self.lv("/home")
        if home is not None:
            lines.append("%s /home xfs defaults 0 2" % ident(home.device))
        swap = self.lv(None)
        if swap is not None and swap.fs == "swap":
            lines.append("%s none swap defaults 0 0" % ident(swap.device))
        esp = self.esp_partition()
        if esp is not None:
            lines.append("%s /boot/efi vfat umask=0077 0 2"
                         % ident(esp.device))
        return lines


def build_plan(machine, system_name: str, home_name: str,
               definition: ImageDefinition, snapshot: str,
               settings: Settings,
               swap_bytes: int = None) -> Plan:
    """Validate the request and compute the full layout.  Raises
    PlanError — before anything is touched — for every layout that
    must not be built."""
    system = machine.by_name(system_name)
    if system is None:
        raise PlanError("There is no disk named %s." % system_name)
    if system.readonly:
        raise PlanError("%s is read-only and cannot be installed onto."
                        % system.path)
    if system.protected:
        raise PlanError(
            "%s is in use by the running system (it holds: %s).  "
            "The installer never touches a disk the live system is "
            "using — pick another disk."
            % (system.path, ", ".join(system.mountpoints)))
    if system.size < MIN_SYSTEM_DISK:
        raise PlanError(
            "%s is %s, smaller than the %s minimum for the system "
            "disk." % (system.path, human_size(system.size),
                       human_size(MIN_SYSTEM_DISK)))

    home = None
    if home_name:
        home = machine.by_name(home_name)
        if home is None:
            raise PlanError("There is no disk named %s." % home_name)
        if home.name == system.name:
            raise PlanError(
                "The /home disk and the system disk must be "
                "different disks (or leave /home on the system disk).")
        if home.readonly:
            raise PlanError("%s is read-only." % home.path)
        if home.protected:
            raise PlanError(
                "%s is in use by the running system (it holds: %s) "
                "and cannot hold /home."
                % (home.path, ", ".join(home.mountpoints)))
        if home.size < MIN_HOME_DISK:
            # The Build 11 lesson: refuse, never silently un-pin.
            raise PlanError(
                "You pinned /home to %s, but that disk is only %s — "
                "too small for a home filesystem (minimum %s).  The "
                "installer will not quietly move /home back onto "
                "the system disk.  Pick a bigger disk for /home, or "
                "choose to keep /home on the system disk."
                % (home.path, human_size(home.size),
                   human_size(MIN_HOME_DISK)))

    plan = Plan(firmware=machine.firmware, system_disk=system,
                home_disk=home, settings=settings, snapshot=snapshot,
                repos=pinned_repos(definition, snapshot),
                definition=definition)

    boot_size = ESP_BYTES if machine.firmware == "efi" else BIOS_BOOT_BYTES
    boot_role = "esp" if machine.firmware == "efi" else "biosboot"
    boot_type = "EF00" if machine.firmware == "efi" else "EF02"
    boot_label = "EFI System" if machine.firmware == "efi" else "BIOS Boot"
    plan.partitions.append(Partition(
        disk=system, number=1, size=boot_size, type_code=boot_type,
        role=boot_role, label=boot_label))
    plan.partitions.append(Partition(
        disk=system, number=2, size=None, type_code="8E00",
        role="pv", label="rootvg physical volume"))
    root_pv = plan.partitions[-1].device
    plan.vgs[ROOT_VG] = root_pv

    if swap_bytes is None:
        swap_bytes = default_swap_bytes(machine.mem_bytes)
    # VG usable space: the PV fills the disk after the boot
    # partition; LVM metadata costs roughly one extent.
    root_vg_bytes = _floor_pe(system.size - boot_size) - PE
    if swap_bytes >= root_vg_bytes:
        raise PlanError(
            "Swap of %s does not fit on %s next to a root filesystem."
            % (human_size(swap_bytes), system.path))

    if home is not None:
        plan.partitions.append(Partition(
            disk=home, number=1, size=None, type_code="8E00",
            role="pv", label="homevg physical volume"))
        plan.vgs[HOME_VG] = plan.partitions[-1].device
        plan.lvs.append(LogicalVolume(
            vg=ROOT_VG, name="swap", size=swap_bytes, fs="swap"))
        plan.lvs.append(LogicalVolume(
            vg=ROOT_VG, name="root", size=None, fs="xfs",
            mountpoint="/"))
        plan.lvs.append(LogicalVolume(
            vg=HOME_VG, name="home", size=None, fs="xfs",
            mountpoint="/home"))
    else:
        usable = root_vg_bytes - swap_bytes
        root_size = _floor_pe(usable // 2)
        if usable >= ROOT_MIN_SINGLE + GIB:
            root_size = max(root_size, ROOT_MIN_SINGLE)
        root_size = min(root_size, usable - PE)
        home_size = usable - root_size
        plan.lvs.append(LogicalVolume(
            vg=ROOT_VG, name="swap", size=swap_bytes, fs="swap"))
        plan.lvs.append(LogicalVolume(
            vg=ROOT_VG, name="root", size=root_size, fs="xfs",
            mountpoint="/"))
        plan.lvs.append(LogicalVolume(
            vg=ROOT_VG, name="home", size=home_size, fs="xfs",
            mountpoint="/home"))
        if home_size < 5 * GIB:
            plan.warnings.append(
                "/home gets only %s on this disk.  It will work, "
                "but a second disk for /home would give it room."
                % human_size(home_size))
    return plan


def _lv_size_text(lv: LogicalVolume) -> str:
    if lv.size is None:
        return "rest of %s" % lv.vg
    return human_size(lv.size)


def render_plan(plan: Plan) -> str:
    """The full plan as plain text.  This exact text is what
    --dry-run prints and what a real install shows before asking
    for the typed confirmation — what you hear is what happens."""
    out = []
    s = plan.settings
    out.append("Access OS install plan")
    out.append("======================")
    out.append("")
    out.append("System definition: %s (profile %s)"
               % (plan.definition.source, plan.definition.profile))
    out.append("Base snapshot: Tumbleweed %s (pinned; floor %s)"
               % (plan.snapshot, MIN_SNAPSHOT))
    out.append("Boot mode: %s" % ("UEFI" if plan.firmware == "efi"
                                   else "legacy BIOS"))
    out.append("Hostname: %s   User: %s   Timezone: %s"
               % (s.hostname, s.username or "(asked at install)",
                  s.timezone))
    out.append("")
    out.append("Disks — EVERYTHING on these disks will be erased:")
    disks = [plan.system_disk] + ([plan.home_disk] if plan.home_disk
                                  else [])
    for disk in disks:
        role = "system" if disk is plan.system_disk else "/home"
        out.append("  %s (%s, %s) — %s disk"
                   % (disk.path, human_size(disk.size),
                      disk.model or disk.tran or "disk", role))
    out.append("")
    out.append("Partitions:")
    for part in plan.partitions:
        size = ("rest of disk" if part.size is None
                else human_size(part.size))
        out.append("  %s — %s, %s (%s)"
                   % (part.device, size, part.label, part.type_code))
    out.append("")
    out.append("Logical volumes:")
    for lv in plan.lvs:
        where = lv.mountpoint or "swap"
        out.append("  %s — %s, %s, mounted at %s"
                   % (lv.device, _lv_size_text(lv), lv.fs, where))
    out.append("")
    out.append("/etc/fstab will contain:")
    for line in plan.fstab_lines():
        out.append("  " + line)
    out.append("")
    out.append("Repositories (%d), snapshot-pinned where upstream "
               "offers snapshots:" % len(plan.repos))
    for repo in plan.repos:
        prio = (" (priority %d)" % repo.priority
                if repo.priority else "")
        out.append("  %s: %s%s" % (repo.alias, repo.url, prio))
    out.append("")
    out.append("Packages: %d to install, %d locked out (KIWI "
               "ignore/delete set)."
               % (len(plan.definition.packages),
                  len(plan.definition.locks)))
    for warning in plan.warnings:
        out.append("")
        out.append("Warning: " + warning)
    return "\n".join(out)
