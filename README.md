# Access OS

Access OS is an accessible Linux distribution built around screen-reader and
accessibility tooling from the start. This repository holds both editions of
the image build trees in one place:

## fedora/ — Fedora-based edition

The shipping base. A Fedora KIWI image with an install-time profile choice:
**Desktop** (default) or **Arcade** (EmulationStation-DE on GNOME).

→ See [fedora/README.md](fedora/README.md) for the Fedora edition's own
documentation, and `fedora/WM-EDITION.md` for the MiracleWM edition notes.

## opensuse/ — openSUSE Tumbleweed-based edition

Access OS, based on openSUSE Tumbleweed. Ships with a plain-text CLI installer
and its own packages built in the Open Build Service project
[home:Boo15mario:AccessOS](https://build.opensuse.org/project/show/home:Boo15mario:AccessOS).

→ See [opensuse/BUILD-NOTES.md](opensuse/BUILD-NOTES.md) for the design
decisions, build state, and open items for the Tumbleweed edition.
