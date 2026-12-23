"""Command-line entry point.

Flow of a run:

1. Enumerate the disks and print them, with the in-use ones named
   as in use.  (This is also all that ``--list-disks`` does.)
2. Choose the system disk — typed by the user, or given with
   ``--system-disk``.  Protected disks are refused either way.
3. If another disk is available, ask whether /home goes on it
   (the Fedora edition's picker question), or take ``--home-disk``.
4. Ask for hostname, user name, timezone (defaults are printed and
   only ever apply to these harmless settings).
5. Print the full plan and the full command list.
6. ``--dry-run`` stops here.  A real run asks for the password and
   then for the target disk's name typed out in full, and only
   then starts executing.

Nothing destructive can happen before step 6's typed confirmation.
"""

from __future__ import annotations

import argparse
import os
import re
import sys

from . import __version__
from .disks import (detect_machine, human_size, load_fake_machine)
from .kiwi import (DEFAULT_PROFILE, DEFAULT_SNAPSHOT, load_definition,
                   validate_snapshot)
from .plan import PlanError, Settings, build_plan, render_plan
from .prompts import (Aborted, ask_choice, ask_password, ask_text,
                      confirm_disk_name, say)
from .execute import DEFAULT_TARGET, render_steps, run_steps, \
    steps_for_plan
from .customize import find_config_sh

USERNAME_RE = re.compile(r"^[a-z_][a-z0-9_-]*$")
HOSTNAME_RE = re.compile(r"^[a-zA-Z0-9][a-zA-Z0-9-]*$")


def print_disks(machine) -> None:
    say("Disks on this machine:")
    if not machine.disks:
        say("  (none found)")
    for disk in machine.disks:
        bits = [disk.path, human_size(disk.size)]
        if disk.model:
            bits.append(disk.model)
        if disk.tran:
            bits.append(disk.tran)
        if disk.removable:
            bits.append("removable")
        if disk.readonly:
            bits.append("READ-ONLY — cannot be used")
        elif disk.protected:
            bits.append("IN USE by the running system (%s) — "
                        "cannot be used"
                        % ", ".join(disk.mountpoints))
        say("  " + " — ".join(bits))


def _choose_disk(machine, question, exclude=()):
    options = []
    disks = []
    for disk in machine.disks:
        if disk in exclude or not disk.usable:
            continue
        options.append("%s — %s%s" % (
            disk.path, human_size(disk.size),
            (" — " + disk.model) if disk.model else ""))
        disks.append(disk)
    if not disks:
        return None
    index = ask_choice(question, options)
    return disks[index]


def _valid_timezone(tz: str) -> bool:
    if tz == "UTC":
        return True
    zoneinfo = "/usr/share/zoneinfo"
    return os.path.isfile(os.path.join(zoneinfo, tz)) and \
        ".." not in tz.split("/")


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(
        prog="accessos-install",
        description="Access OS installer (Tumbleweed edition) — "
                    "a plain-text command-line installer.")
    parser.add_argument("--version", action="version",
                        version="accessos-install " + __version__)
    parser.add_argument("--dry-run", action="store_true",
                        help="print the plan and every command, "
                             "change nothing")
    parser.add_argument("--list-disks", action="store_true",
                        help="list the disks and stop")
    parser.add_argument("--disks-file",
                        help="read a fake machine description from "
                             "this JSON file (forces --dry-run)")
    parser.add_argument("--description-dir",
                        help="path to the KIWI tree (default: the "
                             "tree this installer lives in)")
    parser.add_argument("--profile", default=DEFAULT_PROFILE,
                        help="KIWI profile to install "
                             "(default: %(default)s)")
    parser.add_argument("--snapshot", default=DEFAULT_SNAPSHOT,
                        help="Tumbleweed snapshot to pin core "
                             "repositories to (default: %(default)s, "
                             "the minimum allowed)")
    parser.add_argument("--system-disk",
                        help="system disk name or path, e.g. sdb")
    parser.add_argument("--home-disk",
                        help="/home disk name or path, or 'none'")
    parser.add_argument("--hostname")
    parser.add_argument("--username")
    parser.add_argument("--timezone")
    parser.add_argument("--target", default=DEFAULT_TARGET,
                        help="where to mount the new system "
                             "(default: %(default)s)")
    args = parser.parse_args(argv)

    try:
        snapshot = validate_snapshot(args.snapshot)
    except ValueError as exc:
        say("Error: %s" % exc)
        return 2

    if args.disks_file:
        machine = load_fake_machine(args.disks_file)
        args.dry_run = True
        say("Fake machine loaded from %s — dry-run only, nothing "
            "can be installed." % args.disks_file)
    else:
        machine = detect_machine()

    print_disks(machine)
    if args.list_disks:
        return 0

    try:
        # --- system disk -------------------------------------------
        if args.system_disk:
            system_disk = machine.by_name(args.system_disk)
            if system_disk is None:
                say("Error: there is no disk named %s."
                    % args.system_disk)
                return 2
        else:
            say("")
            system_disk = _choose_disk(
                machine, "Which disk should Access OS be installed "
                         "on?  It will be erased.")
            if system_disk is None:
                say("No usable disk is available.  Nothing was done.")
                return 1

        # --- /home disk --------------------------------------------
        home_disk = None
        if args.home_disk:
            if args.home_disk != "none":
                home_disk = machine.by_name(args.home_disk)
                if home_disk is None:
                    say("Error: there is no disk named %s."
                        % args.home_disk)
                    return 2
        else:
            others = [d for d in machine.disks
                      if d is not system_disk and d.usable]
            if others:
                say("")
                index = ask_choice(
                    "Put /home on its own disk?  A separate /home "
                    "disk becomes one XFS filesystem of its own, "
                    "holding the whole disk.",
                    ["No — keep /home on the system disk"] +
                    ["Yes — %s (%s)" % (d.path, human_size(d.size))
                     for d in others])
                if index > 0:
                    home_disk = others[index - 1]

        # --- settings ----------------------------------------------
        settings = Settings()
        settings.hostname = args.hostname or ask_text(
            "Hostname for the new system", default=settings.hostname)
        if not HOSTNAME_RE.match(settings.hostname):
            say("Error: %r is not a valid hostname."
                % settings.hostname)
            return 2
        settings.username = args.username or ask_text(
            "User name for your account (lowercase, no spaces)")
        if not USERNAME_RE.match(settings.username):
            say("Error: %r is not a valid user name."
                % settings.username)
            return 2
        settings.timezone = args.timezone or ask_text(
            "Timezone (for example America/Chicago)",
            default=settings.timezone)
        if not _valid_timezone(settings.timezone):
            say("Error: %r is not a timezone this system knows."
                % settings.timezone)
            return 2

        definition = load_definition(args.description_dir,
                                     args.profile)
        plan = build_plan(machine, system_disk.name,
                          home_disk.name if home_disk else None,
                          definition, snapshot, settings)
    except PlanError as exc:
        say("")
        say("Cannot install that way: %s" % exc)
        return 1
    except Aborted:
        say("")
        say("Stopped.  Nothing was done.")
        return 1

    say("")
    say(render_plan(plan))
    config_sh = find_config_sh(args.description_dir)
    steps = steps_for_plan(plan, target=args.target,
                           config_sh=config_sh)
    say("")
    say("Commands that will run, in order:")
    say(render_steps(steps))

    if args.dry_run:
        say("")
        say("DRY RUN: nothing was changed.  No disk was erased, "
            "nothing was installed.")
        return 0

    if machine.fake:
        say("This is a fake machine; there is nothing to install onto.")
        return 1
    if os.geteuid() != 0:
        say("A real install must run as root.  Nothing was done.")
        return 1
    if os.path.ismount(args.target):
        say("%s is already a mount point.  Nothing was done."
            % args.target)
        return 1

    try:
        password = ask_password("Password for %s" % settings.username)
        if not confirm_disk_name(system_disk):
            say("Confirmation did not match.  Nothing was done.")
            return 1
        if home_disk is not None and not confirm_disk_name(home_disk):
            say("Confirmation did not match.  Nothing was done.")
            return 1
    except Aborted:
        say("")
        say("Stopped.  Nothing was done.")
        return 1

    steps = steps_for_plan(plan, target=args.target,
                           config_sh=config_sh,
                           user_password=password)
    try:
        run_steps(steps, plan, args.target)
    except RuntimeError as exc:
        say("")
        say(str(exc))
        return 1
    say("")
    say("Access OS is installed on %s.  You can reboot into it now."
        % system_disk.path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
