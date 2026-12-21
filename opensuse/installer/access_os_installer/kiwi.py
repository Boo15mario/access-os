"""Reading the system definition out of the KIWI tree.

The installer does not carry its own copy of the Access OS package
list.  It parses the same KIWI description the image build uses
(``AccessOS.kiwi`` plus its ``this://`` includes) and extracts, for
one profile (default ``Desktop-Live`` and everything that profile
requires):

* the repositories, with priorities and signing keys;
* the package set (``type="image"`` and ``type="bootstrap"``
  sections), in tree order, de-duplicated;
* the lock list — KIWI ``<ignore>`` entries plus ``type="delete"``
  packages.  KIWI's ignore means "never install, even if something
  requires it"; the closest zypper equivalent is a package lock
  added before the install runs, and the delete set is removed
  again afterwards.  The approximation is documented in the README.
  No ignore is currently exempted from that approximation —
  see ``UNLOCKABLE_IGNORES`` below.

If no KIWI tree is found (the installer copied onto a system on its
own), a JSON snapshot of the same data, generated from the tree by
``tools/dump_data.py`` and shipped in ``data/``, is used instead.

Snapshot pinning (Boo15mario's decision, 2026-12-20): core
Tumbleweed repositories are served from
``download.opensuse.org/history/<snapshot>/`` at or after snapshot
20261215 — earlier snapshots carry the CUPS 2.4.21 black-page
regression.  Only the openSUSE core repositories live under the
history tree; Packman and the vendor repositories are not
snapshotted upstream and keep their rolling URLs.
"""

from __future__ import annotations

import json
import os
import re
import xml.etree.ElementTree as ET
from dataclasses import dataclass, field
from urllib.parse import urlsplit

MIN_SNAPSHOT = "20261215"
DEFAULT_SNAPSHOT = "20261215"
DEFAULT_PROFILE = "Desktop-Live"

# KIWI <ignore> entries that must NOT become zypper locks.
#
# Currently empty — every ignore translates to a lock.  The set
# held wallpaper-branding-openSUSE from the first staging until
# 2026-12-21: that package was then the only provider of the
# "wallpaper-branding" capability, and the base pattern chain
# (patterns-base-basic_desktop -> icewm -> desktop-data-openSUSE)
# hard-requires that capability (at exactly
# wallpaper-branding = 84.87.20240405), so a zypper lock on the
# package made the whole install unsolvable (proven by the
# Dec 20 VM test: the solver's only suggestion was to remove the
# lock).  KIWI's <ignore> semantics — "drop the package and any
# requirement on it" — have no zypper-lock equivalent there.
#
# The exemption ended when access-os-branding 1.1 was staged
# with that exact versioned Provides plus the wallpaper payload
# (BUILD-NOTES.md open item 7): the branding package now
# satisfies the capability, so the tree's <ignore> on
# wallpaper-branding-openSUSE (which stays — it is the
# trademark-exclusion mechanism, and still governs any KIWI
# build) translates to a lock like every other ignore, and
# installed systems stop carrying the stock openSUSE wallpaper
# package.  One caveat: the lock is only solvable once branding
# 1.1 is actually published in the OBS repo — until that upload
# lands, an install against the live repo (still branding 1.0,
# no wallpaper provide) would hit the old unsolvable state.
UNLOCKABLE_IGNORES = frozenset()


@dataclass
class Repo:
    alias: str
    url: str
    priority: int = None            # zypper priority (lower wins)
    signing_keys: tuple = ()


@dataclass
class ImageDefinition:
    profile: str
    repos: list = field(default_factory=list)       # of Repo
    packages: list = field(default_factory=list)    # of str
    locks: list = field(default_factory=list)       # ignore entries
    deletes: list = field(default_factory=list)     # type="delete"
    source: str = ""                # where this definition came from


def validate_snapshot(snapshot: str) -> str:
    if not re.fullmatch(r"\d{8}", snapshot or ""):
        raise ValueError(
            "Snapshot must be a Tumbleweed snapshot date, YYYYMMDD "
            "(got %r)." % (snapshot,))
    if snapshot < MIN_SNAPSHOT:
        raise ValueError(
            "Snapshot %s is older than the floor %s.  Snapshots "
            "before %s carry the CUPS 2.4.21 regression that printed "
            "completely black pages; pick %s or later."
            % (snapshot, MIN_SNAPSHOT, MIN_SNAPSHOT, MIN_SNAPSHOT))
    return snapshot


def pin_snapshot(url: str, snapshot: str) -> str:
    """Rewrite an openSUSE core repository URL to its snapshot-pinned
    form under download.opensuse.org/history/<snapshot>/.  URLs that
    are not openSUSE core repositories are returned unchanged."""
    parts = urlsplit(url)
    if parts.netloc != "download.opensuse.org":
        return url
    if not (parts.path.startswith("/tumbleweed/")
            or parts.path.startswith("/update/")):
        return url
    if parts.path.startswith("/history/"):
        return url
    pinned = "/history/%s%s" % (snapshot, parts.path)
    return parts._replace(path=pinned).geturl()


# ----------------------------------------------------------------
# KIWI XML parsing
# ----------------------------------------------------------------

def _iter_description_files(root_file: str):
    """Yield the main KIWI file and every file it includes,
    depth-first, each exactly once."""
    seen = set()
    stack = [os.path.abspath(root_file)]
    while stack:
        path = stack.pop()
        if path in seen or not os.path.isfile(path):
            continue
        seen.add(path)
        yield path
        try:
            tree = ET.parse(path)
        except ET.ParseError:
            continue
        base = os.path.dirname(path)
        for include in tree.getroot().iter("include"):
            ref = include.get("from") or ""
            if ref.startswith("this://"):
                stack.append(os.path.normpath(
                    os.path.join(base, ref[len("this://"):])))


def load_from_tree(description_dir: str,
                   profile: str = DEFAULT_PROFILE) -> ImageDefinition:
    root_file = os.path.join(description_dir, "AccessOS.kiwi")
    if not os.path.isfile(root_file):
        raise FileNotFoundError(
            "No AccessOS.kiwi in %s" % description_dir)

    profiles = {}                   # name -> set of required names
    sections = []                   # (profiles frozenset|None, type,
                                    #  [packages], [ignores])
    repos = []
    for path in _iter_description_files(root_file):
        root = ET.parse(path).getroot()
        for prof in root.iter("profile"):
            requires = {req.get("profile")
                        for req in prof.iter("requires")}
            profiles.setdefault(prof.get("name"), set()).update(requires)
        for section in root.iter("packages"):
            prof_attr = section.get("profiles")
            profs = (frozenset(prof_attr.replace(",", " ").split())
                     if prof_attr else None)
            names = [pkg.get("name") for pkg in section.iter("package")]
            ignores = [ign.get("name") for ign in section.iter("ignore")]
            sections.append((profs, section.get("type") or "image",
                             names, ignores))
        for repo in root.iter("repository"):
            source = repo.find("source")
            if source is None:
                continue
            keys = tuple(sign.get("key")
                         for sign in source.iter("signing")
                         if sign.get("key"))
            prio = repo.get("priority")
            repos.append(Repo(
                alias=repo.get("alias") or source.get("path"),
                url=source.get("path"),
                priority=int(prio) if prio else None,
                signing_keys=keys,
            ))

    # Profile closure: the requested profile plus everything it
    # requires, transitively.
    wanted = set()
    frontier = [profile]
    while frontier:
        name = frontier.pop()
        if name in wanted:
            continue
        wanted.add(name)
        frontier.extend(profiles.get(name, ()))

    packages, locks, deletes = [], [], []
    for profs, sect_type, names, ignores in sections:
        if profs is not None and not (profs & wanted):
            continue
        if sect_type == "delete":
            deletes.extend(names)
            continue
        if sect_type in ("image", "bootstrap"):
            packages.extend(names)
        locks.extend(ignores)

    def dedup(seq):
        seen, out = set(), []
        for item in seq:
            if item not in seen:
                seen.add(item)
                out.append(item)
        return out

    delete_set = set(dedup(deletes))
    lockable_ignores = [name for name in dedup(locks)
                        if name not in UNLOCKABLE_IGNORES
                        or name in delete_set]

    return ImageDefinition(
        profile=profile,
        repos=repos,
        packages=dedup(packages),
        locks=dedup(lockable_ignores + deletes),
        deletes=dedup(deletes),
        source="KIWI tree at %s" % os.path.abspath(description_dir),
    )


# ----------------------------------------------------------------
# Bundled JSON snapshot (fallback when the tree is not present)
# ----------------------------------------------------------------

def _data_dir() -> str:
    return os.path.join(os.path.dirname(os.path.abspath(__file__)),
                        "data")


def load_bundled(profile: str = DEFAULT_PROFILE) -> ImageDefinition:
    path = os.path.join(_data_dir(), "image-definition.json")
    with open(path) as fh:
        data = json.load(fh)
    if data.get("profile") != profile:
        raise ValueError(
            "The bundled definition snapshot is for profile %s, "
            "not %s; run the installer from the KIWI tree instead."
            % (data.get("profile"), profile))
    delete_set = set(data["deletes"])
    locks = [name for name in data["locks"]
             if name not in UNLOCKABLE_IGNORES
             or name in delete_set]
    return ImageDefinition(
        profile=profile,
        repos=[Repo(alias=r["alias"], url=r["url"],
                    priority=r.get("priority"),
                    signing_keys=tuple(r.get("signing_keys", ())))
               for r in data["repos"]],
        packages=list(data["packages"]),
        locks=locks,
        deletes=list(data["deletes"]),
        source="bundled snapshot %s (generated from the KIWI tree)"
               % path,
    )


def definition_to_json(defn: ImageDefinition) -> dict:
    return {
        "profile": defn.profile,
        "repos": [{"alias": r.alias, "url": r.url,
                   "priority": r.priority,
                   "signing_keys": list(r.signing_keys)}
                  for r in defn.repos],
        "packages": defn.packages,
        "locks": defn.locks,
        "deletes": defn.deletes,
    }


def find_description_dir(explicit: str = None) -> str:
    """Locate the KIWI tree: the explicit argument, then the parent
    of the installer directory (the tree the installer lives in),
    then the current directory."""
    candidates = []
    if explicit:
        candidates.append(explicit)
    installer_dir = os.path.dirname(os.path.dirname(
        os.path.abspath(__file__)))
    candidates.append(os.path.dirname(installer_dir))
    candidates.append(os.getcwd())
    for cand in candidates:
        if os.path.isfile(os.path.join(cand, "AccessOS.kiwi")):
            return cand
    return None


def load_definition(description_dir: str = None,
                    profile: str = DEFAULT_PROFILE) -> ImageDefinition:
    found = find_description_dir(description_dir)
    if found:
        return load_from_tree(found, profile)
    return load_bundled(profile)


def pinned_repos(defn: ImageDefinition, snapshot: str) -> list:
    """The definition's repositories with core URLs pinned to the
    chosen snapshot."""
    validate_snapshot(snapshot)
    return [Repo(alias=r.alias, url=pin_snapshot(r.url, snapshot),
                 priority=r.priority, signing_keys=r.signing_keys)
            for r in defn.repos]
