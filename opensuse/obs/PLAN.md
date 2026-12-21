# Access OS Tumbleweed — OBS setup plan (staged 2026-12-20)

Status: account activated (Alek confirmed 2026-12-21) and all
preparation that does not need his credentials is done: osc 1.28.0
is installed in the venv, project-meta.xml is validated, and the
access-os-branding package (spec + source tarball) is staged and
verified complete. What remains is only the signed-in run of the
command sequence at the bottom of this file. The SUSEID
activation email gives the username as **Boo15mario** (capital B), so
every project name, userid, repository URL and osc command in this plan
uses that exact case — OBS home projects preserve username case
(e.g. home:Thaodan). No credentials were entered by Kate and nothing
was uploaded. The activation link in that email was valid for 30
minutes from 17:13 CT on 2026-12-20; whether it was clicked in time is
unconfirmed, and an expired link is replaced by signing in, which
offers to send a fresh one. This is BUILD-NOTES.md open
item 1: the OBS project is the single biggest gap for the Tumbleweed
edition (8 of the 15 OBS items in the package mapping).

## Tooling status (installed 2026-12-21, this VM)

- `osc` 1.28.0 is installed from PyPI in ~/workspace/tools/osc-venv
  (no sudo, the same pattern as the existing copr-cli venv). No
  credentials are configured and no OBS API account call has been
  made — first run will prompt for Alek's username/password.
- Version check note: osc 1.28.0 does not accept `osc --version`
  ("unrecognized arguments"); verify the install with
  ~/workspace/tools/osc-venv/bin/pip show osc instead.
- Below, `osc` means ~/workspace/tools/osc-venv/bin/osc.

## The one step that needed Alek — done

The openSUSE account registered 2026-12-20 as **Boo15mario** is
activated (Alek confirmed 2026-12-21). Everything in this plan is
written for that exact username and case. The project cannot be
renamed cheaply afterwards, which is why the case was fixed in the
staged files before anything is created.

The remaining step is a signed-in session: the staged command
sequence at the bottom of this file creates the project, its
config, and the first package (access-os-branding) — that sequence
is the whole remaining setup; nothing else needs preparing.

## Project

- Name: home:Boo15mario:AccessOS (a subproject of his future home
  project; a dedicated subproject keeps Access OS separate from any
  unrelated experiments in home:Boo15mario).
- Title: Access OS
- Description (public text, in project-meta.xml): names the project
  "Access OS — Based on openSUSE", says what the packages are, and
  carries the no-affiliation wording the Trademark Guidelines want:
  an independent project, not provided, endorsed, or supported by
  SUSE or the openSUSE project.
- Repository: one build repository, openSUSE_Tumbleweed, building
  against openSUSE:Factory's "snapshot" repository path, x86_64
  only. That matches the KIWI tree (x86_64 only) and is the standard
  Tumbleweed target on OBS.
- Snapshot floor (20261215, BUILD-NOTES open item 11): the floor
  governs the KIWI base repositories (pinned to
  download.opensuse.org/history/ at first build). It cannot be
  expressed in OBS project meta — OBS builds always track Factory —
  so the OBS side of the rule is procedural: package builds are
  rolling, and the image's reproducibility comes from the pinned
  base plus the snapshot recorded with each build. No action needed
  in the project itself.

Staged files in this directory:

- project-meta.xml — the project definition above (title,
  description, maintainer, repository), ready to upload.
- project-config — the project config (prjconf). Deliberately
  near-empty: the own packages built clean on COPR without
  project-level tuning, and prjconf entries should be added only
  when a build proves one is needed.
- access-os-branding/access-os-branding.spec — Tumbleweed spec
  skeleton for the first package (see its entry below).
- access-os-branding/access-os-branding-1.0.tar.gz — the spec's
  Source0, staged 2026-12-21: payload taken from
  ~/workspace/access-os-branding-review/ (LICENSE, logos) with the
  os-release replaced by the Tumbleweed edition (byte-identical to
  the block config.sh writes) and NOTICE/README.md reworded to the
  "Based on openSUSE" form. Verified: every file the spec installs
  or references (os-release, NOTICE, LICENSE, README.md,
  logos/access-os-logo.svg, logos/access-os-icon.svg) is inside.

## Packages, in priority order

Priority is "what unblocks the first Tumbleweed build first". All
eight own packages have Fedora specs already — the OBS work is
adaptation, not writing from scratch. The general Fedora→Tumbleweed
spec deltas, true for every package below: drop %{?dist} from
Release; check every BuildRequires/Requires name against Tumbleweed
metadata (openSUSE splits and names differ — the mapping table in
BUILD-NOTES.md is the worked example); replace any Fedora Remix
wording with the sanctioned "Based on openSUSE" wording; OBS
builders have no network, same as COPR, so the vendored-source
approach the Fedora specs already use carries over unchanged.

1. **access-os-branding** — first, because branding is a legal
   must-do for a publishable image (BUILD-NOTES §Branding) and this
   is the package that eventually replaces
   wallpaper-branding-openSUSE and carries Access OS's identity.
   Source: GitHub Boo15mario/access-os-branding; Fedora spec at
   ~/workspace/access-os-branding-review/access-os-branding.spec.
   noarch, static assets, nothing to build — the easiest possible
   first OBS package. Tumbleweed work: the spec skeleton in this
   directory (obs/access-os-branding/) is already adapted; the one
   open decision is whether the package or the KIWI config.sh owns
   the in-image os-release (config.sh already writes the
   openSUSE-flavoured one; the Fedora package ships its own copy —
   pick one owner before the first build; the skeleton's comments
   flag this). The staged tarball's os-release is byte-identical
   to the config.sh block, so the two agree today either way.
2. **access-os-plymouth-theme** — the boot theme; config.sh already
   selects it, guarded on it existing. Source: GitHub
   Boo15mario/access-os-plymouth-theme; Fedora spec (release 4) at
   ~/workspace/plymouth-theme-review/access-os-plymouth-theme.spec.
   noarch. Tumbleweed work: verify the BuildRequires provider for
   rsvg-convert and the plymouth-plugin-two-step /
   plymouth-theme-spinner Requires names against Tumbleweed
   metadata; the theme payload itself is distro-agnostic.
3. **piper-voice-en-us** — the en_US Ryan (high) voice data; without
   it the Piper wiring in config.sh stays inert and Orca falls back
   to espeak-ng. Source: voice files from rhasspy/piper-voices
   (Hugging Face); Fedora spec at
   ~/workspace/piper-packaging/piper-voice-en-us.spec (payload files
   sit next to it). noarch data, trivial spec. Tumbleweed work: its
   Requires points at Fedora's python3-piper-tts name — repoint it
   at whatever package 4 lands as.
4. **piper-tts** (the engine; Fedora: python3-piper-tts, source
   package python-piper-tts 1.4.2) — the one genuinely new piece of
   packaging here. Source: upstream rhasspy/piper (piper1-gpl);
   starting point is Fedora's python-piper-tts spec, which is a
   Fedora project spec, not Boo15mario's — fetch it from Fedora's
   package sources when this package is tackled. Tumbleweed work:
   real porting — Python packaging macros differ, and the
   onnxruntime dependency chain is the known hard part. This is
   BUILD-NOTES open item 2. Until it lands, packages 3's Requires
   cannot be satisfied and the image keeps espeak-ng.
5. **blindpilot** — needed for parity with the Fedora image (it is
   in the Desktop set). Source: upstream serrebidev/BlindPilot
   official Linux tarball (PyInstaller bundle), repacked; Fedora
   spec (0.71.0-2, with the bogus-Provides fix already in) at
   ~/workspace/blindpilot-packaging/blindpilot.spec. Tumbleweed work:
   same vendored-tarball approach; runtime library names (wx/GTK)
   differ on openSUSE, and OBS post-build checks may want
   spec-level adjustments for the bundled libraries. Note the
   desktop entry and wrapper script in the Fedora packaging tree
   carry over.
6. **muse-cli** — parity package. Source: upstream nikships/muse-cli
   wheels, vendored; Fedora spec (0.3.33) at
   ~/workspace/muse-cli-packaging/muse-cli.spec; packaging sources
   also live in GitHub Boo15mario/access-copr. Tumbleweed work: the
   vendored wheels are interpreter-specific — Tumbleweed's rolling
   Python will move under this package, so expect to re-vendor
   wheels per Python minor version (the Fedora tree already has a
   spare cp314 wheel set staged, which hints at the cadence).
7. **codex-cli** — parity package. Source: upstream openai/codex npm
   tarballs, vendored; Fedora spec (0.179.0) at
   ~/workspace/codex-cli-packaging/codex-cli.spec. x86_64 only.
   Tumbleweed work: its Requires on nodejs must be checked —
   openSUSE versions Node packages (nodejs22 and friends) and may
   not provide a bare "nodejs" name.
8. **access-os-arcade-config** — last: the Arcade profile is a later
   stage, and emulationstation-de is in Tumbleweed oss proper, so
   nothing in the Desktop image waits on this. Source: inert ES-DE
   templates; Fedora spec at
   ~/workspace/arcade-config-packaging/access-os-arcade-config.spec.
   noarch. Tumbleweed work: wording only (it says "Fedora Remix");
   the spec's deliberate no-Requires design carries over.

### The other OBS gaps (not own packages — later phases)

- **waydroid** — not in Tumbleweed at all. A full Android-image
  stack, not a spec adaptation; BUILD-NOTES open item 3 leaves it
  "OBS build or drop the feature". Not part of the first project
  population.
- **System76 set** (6: system76-driver, system76-power,
  system76-firmware, firmware-manager, system76-acpi-dkms,
  system76-io-dkms) — Fedora source is the szydell/system76 COPR.
  BUILD-NOTES open item 4: the two dkms modules would more likely
  be KMPs on openSUSE — a build-time decision. Same OBS project can
  host them later; the config.sh detector is already staged and
  inert until they land.
- The WM-edition packages (waygreet, wayclip, and friends, specs in
  ~/workspace/wm-packaging/) are Fedora-edition scope, not part of
  the 15 Tumbleweed gaps; if a Tumbleweed WM edition ever happens,
  this same project is where they would go.

## How the KIWI tree consumes the project

Once the project exists and has published builds, its repository
URL is:

https://download.opensuse.org/repositories/home:/Boo15mario:/AccessOS/openSUSE_Tumbleweed/

(OBS download URLs write the project's colons as ":/" path
segments.) Tree changes, both already anticipated by placeholders:

1. repositories/custom.xml — replace the commented OBS placeholder
   block (lines 37–47) with the live repository element it shows,
   alias obs-boo15mario-access-os, imageinclude="true", source path
   the URL above.
2. teams/desktop.xml — uncomment the OBS package block (around
   lines 143–154): waydroid, access-os-branding,
   access-os-plymouth-theme, piper-tts, piper-voice-en-us,
   muse-cli, codex-cli, blindpilot — uncomment each name only when
   its package actually builds in the project (piper-tts also only
   once package 4 lands under that name; waydroid only if it is
   ever built).
3. Re-validate the description with the KIWI loader, as in
   BUILD-NOTES §Validation, before any build attempt.

Signing: KIWI/zypper will want the project's public key on first
use; OBS serves it at the repository root (repodata/repomd.xml.key
under the same URL). The Fedora tree verifies vendor keys at first
build; do the same here.

## Command sequence (run after the account exists)

Plain text, in order. osc asks for the openSUSE username and
password on first use and stores them in ~/.config/osc/oscrc —
that prompt is his to answer; nothing here pre-fills credentials.

~/workspace/tools/osc-venv/bin/osc meta prj home:Boo15mario:AccessOS -F ~/workspace/access-os-tumbleweed/obs/project-meta.xml
~/workspace/tools/osc-venv/bin/osc meta prjconf home:Boo15mario:AccessOS -F ~/workspace/access-os-tumbleweed/obs/project-config
mkdir -p ~/workspace/access-os-tumbleweed/obs/work
cd ~/workspace/access-os-tumbleweed/obs/work
~/workspace/tools/osc-venv/bin/osc checkout home:Boo15mario:AccessOS
cd home:Boo15mario:AccessOS
~/workspace/tools/osc-venv/bin/osc mkpac access-os-branding
cp ~/workspace/access-os-tumbleweed/obs/access-os-branding/access-os-branding.spec ~/workspace/access-os-tumbleweed/obs/access-os-branding/access-os-branding-1.0.tar.gz access-os-branding/
cd access-os-branding
~/workspace/tools/osc-venv/bin/osc addremove
~/workspace/tools/osc-venv/bin/osc commit -m "Initial packaging: branding for Access OS, based on openSUSE"
~/workspace/tools/osc-venv/bin/osc results home:Boo15mario:AccessOS access-os-branding

Then repeat the mkpac → copy spec+sources → addremove → commit
shape for each remaining package in the priority order above. A
green `osc results` row for access-os-branding is the point where
the KIWI tree changes in the previous section become worth making.
