#!/usr/bin/env python3
"""Regenerate the installer's bundled definition snapshot.

Run from anywhere; it parses the KIWI tree this installer lives in
and writes access_os_installer/data/image-definition.json — the
fallback the installer uses when it runs somewhere the tree is not
present.  Run it whenever the tree's repositories or package set
change.

By Boo15mario.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))))

from access_os_installer.kiwi import (definition_to_json,
                                      load_from_tree)

tree = os.path.dirname(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))))
out = os.path.join(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))), "access_os_installer", "data",
    "image-definition.json")

definition = load_from_tree(tree)
os.makedirs(os.path.dirname(out), exist_ok=True)
with open(out, "w") as fh:
    json.dump(definition_to_json(definition), fh, indent=1)
    fh.write("\n")
print("wrote %s: %d repos, %d packages, %d locks, %d deletes"
      % (out, len(definition.repos), len(definition.packages),
         len(definition.locks), len(definition.deletes)))
