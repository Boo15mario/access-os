# Access OS WM Edition (Tumbleweed) — KIWI description

This folder is the KIWI image description for the **Access OS WM
Edition on openSUSE Tumbleweed**: a separate disk image beside the
main Access OS image (`../AccessOS.kiwi`), with the GNOME desktop
replaced by MiracleWM, greetd + waygreet login, and Boo15mario's
accessible GTK shell components. It is the Tumbleweed counterpart
of `../../fedora/boo15mario-fedora-wm/`.

- `AccessOS-WM.kiwi` — the description (image name
  `AccessOS-WM-Tumbleweed`, version 0.1.1, OEM qcow2 disk image).
  Committed 2026-12-26 from the as-built description in Sarah's
  build area (`~/sarah-wm-evidence/image/description/` on
  hermes-boo), byte-identical to the snapshot kept with the
  config-wm rev8 evidence (`image-rev8/description/`).
- `config.sh` — image configuration: greetd/ssh/wicked
  enablement, the `wmtest` smoke-test account, and the packaged
  component check.

Provenance: this description built the verified Tumbleweed WM disk
image — first the 0.1.1 build, then the config-wm revision 8
rebuild that reused the same prepared KIWI root (artifact
`AccessOS-WM-Tumbleweed.x86_64-0.1.1-config-wm-rev8.qcow2`,
SHA-256 0d07a3f1c877de91a7715cb9f820c8f8f6a9e00181afb4da0869c21afc7d49df;
see `~/sarah-wm-image-rev8-report.md` on hermes-boo).

This remains the test-only image configuration: disposable
`wmtest` account/password hash and a test SSH public key, no
virtual audio device. Not a hardened production release.

Caja: the file manager package was added to the image package
list 2026-12-26 (Alek: "Ship Caja now"); images pick it up on the
next build cycle.
