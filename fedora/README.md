# Access OS

An accessible Fedora Remix: a Fedora 45 Workstation image built for screen-reader users first, with Orca and Piper speech from the live session through the installed system.

This repository holds the ISO build inputs: the KIWI image description and the build scripts. Custom packages live in the COPR repo `boo15mario/access-os` (packaging sources in `Boo15mario/access-copr`); the installer fork is `Boo15mario/anaconda`, branch `access-os`.

## Layout

- `boo15mario-fedora/` — the KIWI description the image is built from (based on the Fedora KIWI descriptions, with customizations documented in `boo15mario-fedora/CUSTOMIZATIONS.md`). Boo15mario's changes live mainly in `config.sh`, `teams/workstation.xml`, and `repositories/custom.xml`.
- `build10.sh` — the current build entry point (Build 10, GNOME 51.2). It runs a fresh prepare, then the create/pack step.
- `run-build-in-buildhost.sh` — runs the KIWI prepare step inside the buildhost rootfs.
- `create-only.sh` — the create/pack step that produces the ISO.

## The image

- Base: Fedora 45 Workstation (GNOME), one image with an install-time profile choice: Desktop (default) or Arcade (EmulationStation-DE on GNOME, autostarting on first login), preselectable with the boot option `inst.accessos_profile=arcade`.
- Orca with Piper TTS (en_US-ryan-high voice) as the default speech path, espeak-ng fallback.
- Extra repos on the installed system: RPM Fusion free/nonfree, System76 COPR, Claude Code, Tailscale, Google Chrome, and the Access OS COPR (anaconda with the Access OS profile support, access-os-arcade-config, piper voice data, muse-cli, blindpilot).
- virt-manager with libvirt and the full QEMU set, Breeze themes, Waydroid.

Latest verified build: Build 10 — live boot, Desktop install, and Arcade install all pass with Orca speaking.

## Fedora notice

Access OS is a Fedora Remix. It is not provided or supported by the Fedora Project; official Fedora releases are at fedoraproject.org.
