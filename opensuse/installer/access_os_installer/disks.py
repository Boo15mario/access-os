"""Disk detection for the Access OS installer.

Disks are described by the :class:`Disk` dataclass.  They come from
two sources:

* ``detect_disks()`` — the real system, via ``lsblk`` JSON output;
* ``load_fake_disks()`` — a JSON file describing a made-up machine,
  used by the test suite and by ``--dry-run`` demonstrations.  Fake
  mode can never install anything (the CLI forces dry-run).

A disk is *protected* when anything in its device tree (the disk
itself or any partition on it) is currently mounted or holds an
active swap area.  The live system the installer runs from always
lives on a protected disk by this definition, which is how the
installer guarantees it can never be pointed at the disk it is
running from.  Protected disks are refused at plan time, not just
hidden from the menu.
"""

from __future__ import annotations

import json
import subprocess
from dataclasses import dataclass, field


@dataclass
class Disk:
    name: str                       # "sda", "nvme0n1", "vdb"
    path: str                       # "/dev/sda"
    size: int                       # bytes
    model: str = ""
    serial: str = ""
    tran: str = ""                  # sata / nvme / usb / virtio / ""
    removable: bool = False
    readonly: bool = False
    # Every mountpoint found anywhere in this disk's device tree,
    # including the "[SWAP]" marker lsblk reports for active swap.
    mountpoints: tuple = ()
    children: tuple = ()            # partition device names, e.g. ("sda1",)

    @property
    def protected(self) -> bool:
        """True when any part of this disk is in use by the running
        system.  Such a disk must never be offered as a target."""
        return len(self.mountpoints) > 0

    @property
    def usable(self) -> bool:
        return not self.protected and not self.readonly


def human_size(num_bytes: int) -> str:
    """Format a byte count the way the installer speaks it: MiB
    below a GiB, whole GiB with one decimal when that is not
    exact."""
    if num_bytes < 1024 ** 3:
        return "%d MiB" % round(num_bytes / float(1024 ** 2))
    gib = num_bytes / float(1024 ** 3)
    if abs(gib - round(gib)) < 0.05:
        return "%d GiB" % round(gib)
    return "%.1f GiB" % gib


def _collect_mountpoints(node: dict) -> list:
    points = [p for p in (node.get("mountpoints") or []) if p]
    for child in node.get("children") or []:
        points.extend(_collect_mountpoints(child))
    return points


def _child_names(node: dict) -> list:
    names = []
    for child in node.get("children") or []:
        names.append(child.get("name", ""))
        names.extend(_child_names(child))
    return names


def detect_disks() -> list:
    """Enumerate whole disks on the running system via lsblk.

    Only real disk devices are returned: loop devices, device-mapper
    nodes and partitions are folded into their parent disk.
    """
    out = subprocess.run(
        ["lsblk", "-J", "-b", "-o",
         "NAME,PATH,SIZE,TYPE,MODEL,SERIAL,TRAN,RM,RO,MOUNTPOINTS"],
        check=True, capture_output=True, text=True,
    ).stdout
    data = json.loads(out)
    disks = []
    for node in data.get("blockdevices", []):
        if node.get("type") != "disk":
            continue
        disks.append(Disk(
            name=node["name"],
            path=node.get("path") or ("/dev/" + node["name"]),
            size=int(node.get("size") or 0),
            model=(node.get("model") or "").strip(),
            serial=(node.get("serial") or "").strip(),
            tran=(node.get("tran") or "").strip(),
            removable=bool(node.get("rm")),
            readonly=bool(node.get("ro")),
            mountpoints=tuple(_collect_mountpoints(node)),
            children=tuple(_child_names(node)),
        ))
    return disks


@dataclass
class Machine:
    """The machine being installed onto: its disks plus the two
    facts the storage plan needs (firmware type, memory size)."""
    disks: list
    firmware: str = "efi"           # "efi" or "bios"
    mem_bytes: int = 0
    fake: bool = False

    def by_name(self, name: str):
        for disk in self.disks:
            if disk.name == name or disk.path == name:
                return disk
        return None


def detect_machine() -> Machine:
    import os
    mem_bytes = 0
    try:
        with open("/proc/meminfo") as fh:
            for line in fh:
                if line.startswith("MemTotal:"):
                    mem_bytes = int(line.split()[1]) * 1024
                    break
    except OSError:
        pass
    firmware = "efi" if os.path.isdir("/sys/firmware/efi") else "bios"
    return Machine(disks=detect_disks(), firmware=firmware,
                   mem_bytes=mem_bytes, fake=False)


def load_fake_machine(path: str) -> Machine:
    """Load a made-up machine from a JSON file (tests, dry-run
    demonstrations).  Format:

        {"firmware": "efi", "mem_bytes": 8589934592,
         "disks": [{"name": "vda", "size": 21474836480,
                    "model": "...", "mountpoints": ["/"]}]}
    """
    with open(path) as fh:
        data = json.load(fh)
    disks = []
    for entry in data.get("disks", []):
        name = entry["name"]
        disks.append(Disk(
            name=name,
            path=entry.get("path") or ("/dev/" + name),
            size=int(entry["size"]),
            model=entry.get("model", ""),
            serial=entry.get("serial", ""),
            tran=entry.get("tran", ""),
            removable=bool(entry.get("removable", False)),
            readonly=bool(entry.get("readonly", False)),
            mountpoints=tuple(entry.get("mountpoints") or ()),
            children=tuple(entry.get("children") or ()),
        ))
    return Machine(disks=disks,
                   firmware=data.get("firmware", "efi"),
                   mem_bytes=int(data.get("mem_bytes", 0)),
                   fake=True)
