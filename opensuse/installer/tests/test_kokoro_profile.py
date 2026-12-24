"""Regression checks for the opt-in Kokoro payload (no speech is generated)."""

import pathlib
import sys
import unittest
import xml.etree.ElementTree as ET

INSTALLER = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(INSTALLER))
from access_os_installer.kiwi import load_from_tree  # noqa: E402

TREE = INSTALLER.parent
OPTIONAL_PACKAGES = {"linux-tts", "audiocpp-tts-model-kokoro-mul"}


class KokoroProfileTests(unittest.TestCase):
    def test_default_keeps_piper_without_kokoro(self):
        definition = load_from_tree(str(TREE))
        self.assertTrue({"piper-tts", "piper-voice-en-us"}.issubset(
            definition.packages))
        self.assertTrue(OPTIONAL_PACKAGES.isdisjoint(definition.packages))

    def test_kokoro_payload_is_explicitly_profile_scoped(self):
        root = ET.parse(TREE / "teams" / "desktop.xml").getroot()
        profiles = root.findall("./profiles/profile[@name='Kokoro']")
        self.assertEqual(len(profiles), 1)
        self.assertNotEqual(profiles[0].get("import"), "true")
        self.assertEqual(root.findall(".//requires[@profile='Kokoro']"), [])
        sections = root.findall("./packages[@profiles='Kokoro']")
        self.assertEqual(len(sections), 1)
        self.assertEqual(sections[0].get("type"), "image")
        self.assertEqual({p.get("name") for p in sections[0].findall("package")},
                         OPTIONAL_PACKAGES)
        for section in root.findall("packages"):
            if any(p.get("name") in OPTIONAL_PACKAGES
                   for p in section.findall("package")):
                self.assertEqual(section.get("profiles"), "Kokoro")

    def test_explicit_kokoro_profile_adds_only_the_optional_payload(self):
        # Both loads include unscoped bootstrap/base entries. Selecting the
        # optional profile adds precisely its two explicitly named packages.
        optional = load_from_tree(str(TREE), profile="Kokoro")
        unselected = load_from_tree(str(TREE), profile="__no_profile__")
        self.assertEqual(set(optional.packages) - set(unselected.packages),
                         OPTIONAL_PACKAGES)
        self.assertEqual(optional.locks, unselected.locks)
        self.assertEqual(optional.deletes, unselected.deletes)
        self.assertEqual(optional.repos, unselected.repos)


if __name__ == "__main__":
    unittest.main()
