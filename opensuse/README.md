# Access OS — Tumbleweed edition (KIWI description)

Access OS — Based on openSUSE. A parallel flavour of Access OS built
on openSUSE Tumbleweed, staged 2026-12-19. The Fedora KIWI tree
(`~/workspace/fedora-custom-image/boo15mario-fedora/`) remains the
shipping base; this tree mirrors its structure:

- `AccessOS.kiwi` — main description (Desktop-Live profile only)
- `repositories/` — `core.xml` (Tumbleweed oss/non-oss/update),
  `custom.xml` (Packman, Cisco OpenH264, libdvdcss, vendor repos)
- `components/` — base, boot, desktop and live components
- `teams/desktop.xml` — the Access OS package layer (mirror of the
  Fedora tree's `teams/workstation.xml`)
- `config.sh` — image configuration; the distro-agnostic Access OS
  logic from the Fedora build, ported
- `BUILD-NOTES.md` — the Fedora → Tumbleweed package mapping table,
  verification record, and open items
- `KOKORO.md` — optional Kokoro profile (`Kokoro`, off by default), user-level
  audiocpp activation and return to Piper; Piper remains the default

Local staging only: nothing here is pushed or published, no OBS
project exists yet, and no image build has been attempted in this
stage. The installer is an open decision pending the Agama audit.
