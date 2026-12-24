"""Plan-generation tests for the Access OS installer.

Run with the standard library only:

    python3 -m unittest discover -s installer/tests -v

The fake machine mirrors the Agama audit VMs: a 20 GiB live disk
(vda, mounted at /, therefore protected), a 30 GiB disk (vdb), a
40 GiB disk (vdc), and a 1 GiB disk (vdd) that exists to prove a
pinned /home is refused — never silently dropped — when the home
disk is too small.
"""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))))

from access_os_installer.disks import load_fake_machine
from access_os_installer.kiwi import (ImageDefinition, Repo,
                                      pin_snapshot, validate_snapshot)
from access_os_installer.plan import (PlanError, Settings,
                                      build_plan, render_plan)

HERE = os.path.dirname(os.path.abspath(__file__))


def fake_definition():
    return ImageDefinition(
        profile="Desktop-Live",
        repos=[Repo("tumbleweed-oss",
                    "https://download.opensuse.org/tumbleweed/repo/oss/"),
               Repo("packman-essentials",
                    "https://ftp.gwdg.de/pub/linux/misc/packman/suse/"
                    "openSUSE_Tumbleweed/Essentials/", priority=90)],
        packages=["patterns-gnome-gnome", "orca", "kernel-default"],
        locks=["pipewire-config-raop"],
        deletes=["pipewire-config-raop"],
        source="test fixture",
    )


class PlanTests(unittest.TestCase):
    def setUp(self):
        self.machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        self.settings = Settings(username="boo")

    def plan(self, system="vdb", home="vdc"):
        return build_plan(self.machine, system, home,
                          fake_definition(), "20261215", self.settings)

    def test_pinned_home_layout(self):
        plan = self.plan()
        # Plain partitions, no LVM: boot, swap and root on the
        # system disk; one whole-disk home partition on the
        # second disk.
        boot = plan.esp_partition()
        self.assertEqual(boot.device, "/dev/vdb1")
        swap = plan.swap_partition()
        self.assertEqual(swap.device, "/dev/vdb2")
        self.assertEqual(swap.fs, "swap")
        root = plan.part_for("/")
        self.assertEqual(root.device, "/dev/vdb3")
        self.assertEqual(root.fs, "xfs")
        self.assertIsNone(root.size)        # rest of the disk
        home = plan.part_for("/home")
        self.assertEqual(home.device, "/dev/vdc1")
        self.assertEqual(home.fs, "xfs")
        self.assertIsNone(home.size)        # whole home disk
        for part in plan.partitions:
            self.assertNotIn("mapper", part.device)

    def test_pinned_home_is_in_fstab(self):
        plan = self.plan()
        lines = plan.fstab_lines()
        self.assertTrue(any(line.startswith("/dev/vdc1 /home xfs")
                            for line in lines))
        self.assertTrue(any(line.startswith("/dev/vdb3 / xfs")
                            for line in lines))

    def test_live_disk_refused_as_system(self):
        with self.assertRaises(PlanError):
            self.plan(system="vda", home=None)

    def test_live_disk_refused_as_home(self):
        with self.assertRaises(PlanError):
            self.plan(system="vdb", home="vda")

    def test_same_disk_for_both_refused(self):
        with self.assertRaises(PlanError):
            self.plan(system="vdb", home="vdb")

    def test_tiny_pinned_home_refused_not_dropped(self):
        # vdd is 1 GiB: the plan must fail loudly.  Silently moving
        # /home back to the system disk is the Build 11 bug and
        # must never come back.
        with self.assertRaises(PlanError) as caught:
            self.plan(system="vdb", home="vdd")
        self.assertIn("will not quietly move /home", str(caught.exception))

    def test_single_disk_layout(self):
        plan = self.plan(home=None)
        # No home partition at all: /home lives inside /.
        self.assertIsNone(plan.part_for("/home"))
        self.assertIsNone(plan.home_disk)
        disks = {part.disk.name for part in plan.partitions}
        self.assertEqual(disks, {"vdb"})
        root = plan.part_for("/")
        self.assertEqual(root.fs, "xfs")
        self.assertIsNone(root.size)        # rest of the disk
        lines = plan.fstab_lines()
        self.assertFalse(any(" /home " in line for line in lines))

    def test_render_mentions_everything(self):
        text = render_plan(self.plan())
        for needle in ("/dev/vdb", "/dev/vdc",
                       "/home", "xfs", "20261215"):
            self.assertIn(needle, text)
        self.assertNotIn("rootvg", text)
        self.assertNotIn("homevg", text)


class SnapshotTests(unittest.TestCase):
    def test_core_repo_is_pinned(self):
        url = pin_snapshot(
            "https://download.opensuse.org/tumbleweed/repo/oss/",
            "20261215")
        self.assertEqual(
            url,
            "https://download.opensuse.org/history/20261215/"
            "tumbleweed/repo/oss/")

    def test_update_repo_is_pinned(self):
        url = pin_snapshot(
            "https://download.opensuse.org/update/tumbleweed/",
            "20261220")
        self.assertEqual(
            url,
            "https://download.opensuse.org/history/20261220/"
            "update/tumbleweed/")

    def test_packman_is_not_pinned(self):
        url = ("https://ftp.gwdg.de/pub/linux/misc/packman/suse/"
               "openSUSE_Tumbleweed/Essentials/")
        self.assertEqual(pin_snapshot(url, "20261215"), url)

    def test_snapshot_floor_enforced(self):
        with self.assertRaises(ValueError):
            validate_snapshot("20261201")
        self.assertEqual(validate_snapshot("20261215"), "20261215")
        self.assertEqual(validate_snapshot("20270101"), "20270101")

    def test_snapshot_shape_enforced(self):
        with self.assertRaises(ValueError):
            validate_snapshot("1215")


class TreeParseTests(unittest.TestCase):
    """The real KIWI tree must parse into a sane definition."""

    def test_tree(self):
        from access_os_installer.kiwi import load_definition
        defn = load_definition()
        self.assertGreaterEqual(len(defn.repos), 8)
        self.assertIn("patterns-gnome-gnome", defn.packages)
        self.assertIn("orca", defn.packages)
        self.assertIn("kernel-default", defn.packages)
        self.assertIn("pipewire-config-raop", defn.locks)
        aliases = [r.alias for r in defn.repos]
        self.assertIn("tumbleweed-oss", aliases)
        self.assertIn("packman-essentials", aliases)

    def test_openh264_names(self):
        # Dec 20 VM test: "openh264" is only a source package in
        # the Cisco repo (no provider), and its gstreamer plugin
        # requires a libopenh264.so.7 the repo no longer ships.
        from access_os_installer.kiwi import load_definition
        defn = load_definition()
        self.assertNotIn("openh264", defn.packages)
        self.assertNotIn("gstreamer-plugin-openh264", defn.packages)
        self.assertIn("libopenh264-8", defn.packages)
        self.assertIn("mozilla-openh264", defn.packages)

    def test_wallpaper_ignore_is_a_lock(self):
        # The tree still ignores wallpaper-branding-openSUSE, and
        # since access-os-branding 1.1 provides the
        # wallpaper-branding capability itself (exact
        # 84.87.20240405), the ignore now translates to a lock
        # like any other — the kiwi.UNLOCKABLE_IGNORES exemption
        # it needed while it was the only provider is gone.
        from access_os_installer.kiwi import load_definition
        defn = load_definition()
        self.assertIn("wallpaper-branding-openSUSE", defn.locks)

    def test_update_repo_comes_from_the_mirror_unpinned(self):
        # The history tree has no usable update/ repo (404 for
        # 20261215, https->http redirect for 20261219), so the
        # tree takes the update repo from the GWDG mirror and it
        # stays rolling while the core repos pin.
        from access_os_installer.kiwi import (load_definition,
                                              pinned_repos)
        defn = load_definition()
        update = [r for r in defn.repos
                  if r.alias == "tumbleweed-update"]
        self.assertEqual(len(update), 1)
        self.assertEqual(
            update[0].url,
            "https://ftp.gwdg.de/pub/opensuse/update/tumbleweed/")
        pinned = {r.alias: r.url
                  for r in pinned_repos(defn, "20261215")}
        self.assertEqual(pinned["tumbleweed-update"],
                         update[0].url)
        self.assertIn("/history/20261215/", pinned["tumbleweed-oss"])

    def test_bundled_snapshot_matches(self):
        from access_os_installer.kiwi import load_bundled
        defn = load_bundled()
        self.assertIn("libopenh264-8", defn.packages)
        self.assertNotIn("gstreamer-plugin-openh264", defn.packages)
        # Bundled path applies the same (now empty) exemption set
        # as the tree path: the wallpaper ignore locks there too.
        self.assertIn("wallpaper-branding-openSUSE", defn.locks)


class StepTests(unittest.TestCase):
    """The step list built from a plan — the Dec 21 fix pass for
    the defects the Dec 20 VM install test found, plus the
    Dec 23 no-LVM layout (plain partitions, XFS filesystems)."""

    def setUp(self):
        from access_os_installer.execute import steps_for_plan
        machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        plan = build_plan(machine, "vdb", "vdc", fake_definition(),
                          "20261215", Settings(username="boo"))
        self.steps = steps_for_plan(plan)

    def titles(self):
        return [step.title for step in self.steps]

    def index_of(self, needle, in_argv=False):
        for i, step in enumerate(self.steps):
            haystack = " ".join(step.argv or []) if in_argv \
                else step.title
            if needle in haystack:
                return i
        self.fail("no step matching %r" % needle)

    def test_old_vgs_removed_before_partitioning(self):
        # Re-running over a disk that already carries an install
        # must work: VGs on each target disk are removed (and
        # signatures wiped) before sgdisk repartitions it.
        for disk in ("/dev/vdb", "/dev/vdc"):
            cleanup = self.index_of("Remove any old volume groups "
                                    "on %s" % disk)
            zap = self.index_of("Erase and partition %s" % disk)
            self.assertLess(cleanup, zap)
            script = " ".join(self.steps[cleanup].argv)
            self.assertIn("vgremove", script)
            self.assertIn("wipefs", script)
            self.assertIn(disk, script)

    def test_no_lvm_steps_anywhere(self):
        # The layout is plain partitions (2026-12-23): no step may
        # create physical volumes, volume groups or logical
        # volumes.  (The per-disk cleanup step still *removes* old
        # VGs a previous install left behind; that is its job.)
        for step in self.steps:
            argv = " ".join(step.argv or [])
            for tool in ("pvcreate", "vgcreate", "lvcreate"):
                self.assertNotIn(tool, argv, step.title)

    def test_filesystems_made_on_partitions(self):
        root_mkfs = self.index_of("Make XFS filesystem on "
                                  "/dev/vdb3", in_argv=False)
        home_mkfs = self.index_of("Make XFS filesystem on "
                                  "/dev/vdc1", in_argv=False)
        self.assertIn("mkfs.xfs", " ".join(self.steps[root_mkfs].argv))
        self.assertIn("mkfs.xfs", " ".join(self.steps[home_mkfs].argv))
        swap = self.index_of("Make swap area on /dev/vdb2",
                             in_argv=False)
        self.assertIn("mkswap", " ".join(self.steps[swap].argv))

    def test_mounts_use_partitions(self):
        root_mount = self.index_of("Mount the new root filesystem")
        self.assertEqual(self.steps[root_mount].argv,
                         ["mount", "/dev/vdb3", "/mnt/accessos"])
        home_mount = self.index_of("Mount the new /home filesystem")
        self.assertEqual(self.steps[home_mount].argv,
                         ["mount", "/dev/vdc1",
                          "/mnt/accessos/home"])

    def test_single_disk_has_no_home_mount_step(self):
        from access_os_installer.execute import steps_for_plan
        machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        plan = build_plan(machine, "vdb", None, fake_definition(),
                          "20261215", Settings(username="boo"))
        steps = steps_for_plan(plan)
        titles = [step.title for step in steps]
        self.assertNotIn("Mount the new /home filesystem", titles)
        self.assertIn("Mount the new root filesystem", titles)

    def test_target_directory_created_before_mount(self):
        mkdir = self.index_of("Create the target directory")
        mount = self.index_of("Mount the new root filesystem")
        self.assertLess(mkdir, mount)
        self.assertEqual(self.steps[mkdir].argv[:2],
                         ["mkdir", "-p"])

    def test_chroot_binds_are_recursive(self):
        # A plain --bind of /sys hides efivarfs, and the chroot's
        # shim-install then cannot write the UEFI boot entry.
        binds = [step for step in self.steps
                 if step.title.startswith("Bind-mount /")]
        self.assertEqual(len(binds), 4)
        for step in binds:
            self.assertIn("--rbind", step.argv)
            self.assertNotIn("--bind", step.argv)
        sys_bind = [step for step in binds
                    if step.title == "Bind-mount /sys into the "
                                      "new system"]
        self.assertEqual(len(sys_bind), 1)

    def test_target_made_rprivate_after_binds(self):
        # The live system's mounts are shared-propagation: without
        # this step, unmounting the rbind clones at cleanup can
        # propagate back and unmount the live system's own
        # /dev/pts and friends (Dec 21 VM re-test).
        binds = [i for i, step in enumerate(self.steps)
                 if step.title.startswith("Bind-mount /")]
        private = self.index_of("Keep the target's mounts private",
                                in_argv=False)
        configure = self.index_of(
            "Configure the new system", in_argv=False)
        self.assertGreater(private, max(binds))
        self.assertLess(private, configure)
        self.assertEqual(self.steps[private].argv,
                         ["mount", "--make-rprivate",
                          "/mnt/accessos"])

    def test_unmount_step_has_lazy_fallback(self):
        # The rbind of /run clones the live session's busy
        # /run/user/<uid> mount into the target; a plain
        # umount -R fails on it and leaves the target mounted
        # (Dec 21 VM re-test, run 1).  The final step must fall
        # back to a lazy unmount.
        last = self.steps[-1]
        self.assertEqual(last.title, "Unmount the new system")
        joined = " ".join(last.argv)
        self.assertIn("umount -R", joined)
        self.assertIn("||", joined)
        self.assertIn("umount -R -l", joined)

    def test_customize_creates_wheel_group_before_useradd(self):
        # The installer's sudo design needs the wheel group, but
        # current Tumbleweed only creates it via the
        # system-group-wheel package, which is not in the package
        # set (Dec 23 VM re-proof: useradd died on the missing
        # group).  The chroot script must create the group when
        # absent, before useradd runs.
        from access_os_installer.customize import customize_script
        machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        plan = build_plan(machine, "vdb", "vdc", fake_definition(),
                          "20261215", Settings(username="boo"))
        script = customize_script(plan)
        self.assertIn("groupadd --system wheel", script)
        self.assertLess(script.index("groupadd --system wheel"),
                        script.index("useradd"))

    def test_customize_enables_networkmanager(self):
        # Networking is an install-time decision on openSUSE and
        # no preset this package set ships enables
        # NetworkManager: the Dec 23 branding 1.2 VM proof found
        # the installed system booting with NetworkManager
        # disabled and the NIC down.  The chroot script must
        # enable it - systemctl plus the belt-and-braces wants
        # symlinks, the pattern config.sh uses for the System76
        # detector - together with NetworkManager-wait-online.
        from access_os_installer.customize import customize_script
        machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        plan = build_plan(machine, "vdb", "vdc", fake_definition(),
                          "20261215", Settings(username="boo"))
        script = customize_script(plan)
        self.assertIn("systemctl enable NetworkManager.service",
                      script)
        self.assertIn("NetworkManager-wait-online.service", script)
        self.assertIn("multi-user.target.wants/"
                      "NetworkManager.service", script)
        self.assertIn("network-online.target.wants/"
                      "NetworkManager-wait-online.service", script)

    def test_failure_message_does_not_claim_a_mount(self):
        # Steps that fail before anything is mounted must not be
        # reported as "left mounted".
        from access_os_installer.execute import Step, run_steps
        machine = load_fake_machine(
            os.path.join(HERE, "fake-disks.json"))
        plan = build_plan(machine, "vdb", "vdc", fake_definition(),
                          "20261215", Settings(username="boo"))
        steps = [Step("Fail on purpose", argv=["/bin/false"])]
        with self.assertRaises(RuntimeError) as caught:
            run_steps(steps, plan, "/tmp/accessos-no-such-target")
        message = str(caught.exception)
        self.assertIn("nothing has been booted into", message)
        self.assertIn("If the new system was already mounted",
                      message)


if __name__ == "__main__":
    unittest.main()
