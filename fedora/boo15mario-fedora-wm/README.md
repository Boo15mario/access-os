# Access OS WM Edition — KIWI description

This folder is the KIWI image description for the **Access OS WM
Edition**: a separate ISO beside the main Access OS image
(`../boo15mario-fedora/`), with the GNOME desktop replaced by
MiracleWM, greetd + waygreet login, and Boo15mario's accessible GTK
shell components.

- `Fedora.kiwi` — the description; builds profiles `MiracleWM-Live`
  and `MiracleWM-Disk` (upstream Fedora MiracleWM spin profiles).
- `teams/accessos-wm.xml` — Boo15mario's additions for this edition,
  including the clearly marked placeholder block for the component
  packages that are not packaged yet.
- `config.sh` — image configuration: the main image's config.sh with
  the GNOME-specific parts replaced by the WM session wiring
  (greetd enablement; greetd/waygreet configuration and the default
  MiracleWM session config seeded from Boo15mario/access-os-config's
  `wm/` subtree, which is the source of truth for those files).
- Everything else (`components/`, `repositories/`, `teams/base.xml`,
  `teams/miraclewm.xml`, grub templates, boot scripts) is carried
  over unchanged from `../boo15mario-fedora/`.

Build with `../build-wm.sh`. Full documentation: `../WM-EDITION.md`.
