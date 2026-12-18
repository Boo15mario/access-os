# Access OS WM Edition

The WM Edition is a **separate Access OS ISO** whose desktop is the
MiracleWM tiling compositor with Boo15mario's accessible GTK shell
components, instead of GNOME. It exists because the stock MiracleWM
shell (QuickShell / DankMaterialShell) exposes no AT-SPI tree at all
— its bar, dock and launcher are silent to a screen reader — while
MiracleWM itself tracks keyboard focus correctly and GTK
applications are fully visible to Orca (both verified in a VM test
of the Fedora 45 Miracle spin, miracle-wm 0.11.0, on 2026-12-17).

## How it relates to the main ISO

- Same base: Fedora 45, the same repositories (Fedora, RPM Fusion,
  Boo15mario's `boo15mario/access-os` COPR, System76 COPR, Claude
  Code, Tailscale, Chrome), the same legal posture (a Fedora Remix:
  generic-release/generic-logos replace the Fedora branding
  packages, the Remix notice ships in the image), the same
  accessibility wiring (Orca, speech-dispatcher with Piper as the
  default voice and espeak-ng as fallback), and most of the same
  additions (claude-code, google-chrome-stable, tailscale, the QEMU
  set, Waydroid, muse-cli, BlindPilot, Access OS branding and
  Plymouth theme).
- Different desktop: MiracleWM + greetd/waygreet instead of
  GNOME + GDM; no Breeze/GNOME theming and no dconf defaults.
- Not carried over: the Arcade set (mame, retroarch,
  EmulationStation-DE, access-os-arcade-config). The Arcade profile
  belongs to the main image's install-time profile system; the WM
  Edition has no profiles (see below). It can be added later as
  ordinary packages if wanted.
- The description lives in `boo15mario-fedora-wm/` beside the main
  description `boo15mario-fedora/`; build with `build-wm.sh`
  (which uses `run-build-in-buildhost-wm.sh` and
  `create-only-wm.sh`, outputs to `build-output-wm/`).

## How it works with the installer

Both ISOs install with the same anaconda fork
(Boo15mario/anaconda, `access-os` branch, COPR build
45.30-4.accessos). The difference is where the desktop choice lives:

- **Main ISO:** one image, and the Desktop / Arcade choice is made
  at install time through the fork's profile machinery
  (AccessOSProfile, applied by the installer's profile task).
- **WM ISO:** there is no install-time choice to make. The
  MiracleWM session is the image's baked-in default — greetd is the
  display manager, waygreet is its greeter, and every new user gets
  the Access OS MiracleWM session configuration (seeded from
  Boo15mario/access-os-config's `wm/` subtree). The fork's
  profile selector is simply not exercised.
- The fork changes that are about the installer itself still apply
  unchanged: Orca starts in the live installer when the session
  screen-reader setting is on (change 4), the liveinst kernel
  fallback (change 1), no preset of the default target (change 2),
  and the `accessos` anaconda profile data (change 3). The image
  also keeps the anaconda post-script that forces the installed
  system to boot to graphical.target (Build 6 fix).

## Component → repo → package status

| Component | Repository | Package status |
|---|---|---|
| Compositor | upstream miracle-wm | **Fedora 45: `miracle-wm` 0.11.0-1.fc45** |
| Login daemon | upstream greetd | **Fedora 45: `greetd` 0.10.3** |
| Greeter | Boo15mario/waygreet | Not packaged yet |
| Shell (launcher + panel) | Boo15mario/wayshell | Not packaged yet (prototype code lives on the test host) |
| Tray / status | Boo15mario/waytray | Not packaged yet |
| Notifications | Boo15mario/waynotify | Not packaged yet |
| Sound events | Boo15mario/waysounds | Not packaged yet (code pushed 2026-12-17) |
| Volume/brightness OSD | Boo15mario/wayosd | Not packaged yet (code pushed 2026-12-17) |
| Lock screen | Boo15mario/waylock | Not packaged yet (no code yet) |
| Clipboard | Boo15mario/wayclip | Not packaged yet; needs the ext-data-control port first |
| System monitor | Boo15mario/procwatch | Not packaged yet |
| PipeWire mixer | Boo15mario/wayvol | Not packaged yet |
| Default-app chooser | Boo15mario/xdg-chooser | Not packaged yet |
| Session configuration | Boo15mario/access-os-config (`wm/` subtree) | Not packaged yet (as `access-os-config-wm`); config.sh seeds the same files meanwhile |
| Screen reader | Fedora | **Fedora 45: `orca`** |
| Speech | Fedora + COPR | **Fedora: `speech-dispatcher`, `python3-piper-tts`, `espeak-ng`; COPR: `piper-voice-en-us`** |
| Session helpers | Fedora | **Fedora: `gtk4-layer-shell`, `wireplumber` (wpctl), `brightnessctl`** |

In the KIWI description, only packages that exist are named as
package entries. The unpackaged components are a clearly marked
comment block in `boo15mario-fedora-wm/teams/accessos-wm.xml`, so
the description never references a package that would fail a build.

## Packaging TODO (before a WM build makes sense)

1. Package each component above into COPR `boo15mario/access-os`
   under its repository name, following the established pattern
   (spec + `.copr/Makefile`, SRPM built in the Fedora 45 chroot,
   install-tested before the image references it).
   - `waygreet` first — greetd has nothing to run without it.
   - `wayshell` — move the Orca-tested prototype code from the test
     host into the repo, providing `/usr/bin/wayshell-panel` and
     `/usr/bin/wayshell-launcher` (the names the seeded session
     config calls).
   - `waytray` must provide `waytray-daemon`; `waynotify`,
     `waysounds`, `wayosd`, `waylock` provide their own names —
     the seeded `config.yaml` in access-os-config is the contract.
   - `wayclip` needs its protocol port first: Mir/MiracleWM does
     not implement `zwlr_data_control_manager_v1`; it implements
     the standardised `ext_data_control_manager_v1`, which
     MiracleWM 0.10+ enables.
   - `access-os-config-wm` — a noarch package installing the `wm/`
     subtree from Boo15mario/access-os-config at system paths.
2. As each package lands, move its line in
   `boo15mario-fedora-wm/teams/accessos-wm.xml` out of the
   placeholder comment block into the real package list.
3. Sync `boo15mario-fedora-wm/` into the build tree
   (`~/workspace/fedora-custom-image/`) alongside
   `boo15mario-fedora/`, then run `build-wm.sh`. Its check set
   gates the WM specifics (miracle-wm and greetd present, GNOME/GDM
   absent, greetd enabled, seeded session config present and not
   starting the DMS shell, Piper wiring) on top of the main
   build's structural checks.
