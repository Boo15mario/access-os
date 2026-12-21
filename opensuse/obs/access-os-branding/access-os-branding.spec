Name:           access-os-branding
Version:        1.1
Release:        1
Summary:        Branding for Access OS, based on openSUSE

# License is MIT (decision by Alek, 2026-12-21): the artwork repo
# (Boo15mario/access-os-artwork) declares MIT in its default.nix
# meta, and that declaration wins over the CC0-1.0 this spec
# carried before. The single License field covers the whole
# package; the tarball's LICENSE file carries the MIT text.
License:        MIT
URL:            https://github.com/Boo15mario/access-os-branding
Source0:        %{name}-%{version}.tar.gz

BuildArch:      noarch

# Distribution-release replacement (route (a), decided by Alek
# 2026-12-21; BUILD-NOTES.md open item 7): this package, not
# openSUSE-release, is the image's release package. The forms
# mirror Aeon-release (verified against the real Aeon-release and
# openSUSE-release 20261219 RPMs): an unversioned
# distribution-release provide, a self-conflict on the same
# capability so only one provider can be installed, and the
# product-identity provides the .prod file describes. The KIWI
# tree ignores openSUSE-release; without the conflict the two
# packages would file-conflict on /usr/lib/os-release,
# /etc/os-release and /etc/products.d/. Nothing in the Tumbleweed
# oss repo requires openSUSE-release by name, and every
# distribution-release requirement there (aaa_base, the kernels,
# patterns-base-minimal_base, ...) is unversioned, so the
# unversioned provide satisfies them all. Deliberately NOT
# mirrored from the model packages: a product_flavor(AccessOS)
# self-require (theirs is generated from their .prod by the
# product builder; nothing provides ours, so it would make this
# package uninstallable) and Aeon's kernel < 4.4 conflict (an
# Aeon-specific guard, not part of the release pattern).
Provides:       distribution-release
Conflicts:      distribution-release
Provides:       product() = AccessOS
Provides:       product(AccessOS) = 0.1-0
Provides:       product-cpeid() = cpe%%3A%%2Fo%%3Aaccess_os%%3Aaccessos%%3A0.1
Provides:       product-endoflife()
Provides:       product-label() = AccessOS
Provides:       product-update() = dup
Provides:       product-url(releasenotes) = http%%3A%%2F%%2Fdoc.opensuse.org%%2Frelease%%2Dnotes%%2Fx86_64%%2FopenSUSE%%2FTumbleweed%%2Frelease%%2Dnotes%%2DopenSUSE.rpm
Provides:       system-installation() = AccessOS
Provides:       suse-release = %{version}-%{release}
Provides:       suse-release-oss = %{version}-%{release}
# The %post scriptlet links the baseproduct file with ln(1);
# Aeon-release requires coreutils for the same reason.
Requires:       coreutils
# Wallpaper-branding replacement (BUILD-NOTES.md open item 7,
# staged 2026-12-21): desktop-data-openSUSE requires
# wallpaper-branding = 84.87.20240405 exactly (verified against
# live Tumbleweed oss metadata; the five other requirers are
# unversioned), so the provide carries that exact version — it
# is the wallpaper-branding family's version scheme, not this
# package's own version. The self-conflict mirrors
# wallpaper-branding-openSUSE (and plymouth-branding-openSUSE):
# only one wallpaper-branding provider can be installed. The
# KIWI tree keeps its <ignore> on wallpaper-branding-openSUSE
# (the trademark-exclusion mechanism); this package is what
# satisfies the capability instead.
Provides:       wallpaper-branding = 84.87.20240405
Conflicts:      wallpaper-branding

%description
Access OS — Based on openSUSE. Access OS is an accessibility-focused
distribution built by Boo15mario on openSUSE Tumbleweed. This package
is the distribution's release and branding package: it provides the
distribution-release capability (replacing openSUSE-release, which
the image does not ship), installs the os-release identity at
/usr/lib/os-release with the /etc/os-release symlink, ships the
Access OS product definition (AccessOS.prod), Access OS's own zypp
vendor-stickiness configuration, the console/network login banners
and login message (issue.d, issue.net, motd.d), the legal notice,
the Access OS logo artwork, and the default wallpaper — this
package is the image's wallpaper-branding provider.

Access OS is an independent project. It is not provided, endorsed, or
supported by SUSE or the openSUSE project. Official openSUSE software
is available at https://www.opensuse.org/

# Tumbleweed notes (differences from the Fedora spec this adapts):
# - No %%{?dist} in Release (openSUSE does not use it).
# - Wording follows the openSUSE Trademark Guidelines: own name plus
#   the sanctioned "Based on openSUSE" tag-line, no openSUSE marks.
# - The os-release payload in the source tarball is the
#   Tumbleweed-edition one (ID_LIKE="opensuse suse", tag-line in
#   PRETTY_NAME). Ownership decided 2026-12-21 (Alek): this
#   package is the single owner of os-release — it installs the
#   file at /usr/lib/os-release, the path openSUSE's own
#   *-release packages use — and the KIWI tree's config.sh no
#   longer writes it. There is deliberately no second copy under
#   %%{_datadir}: nothing consumes one, and a reference copy is
#   how the two sources drifted into dual ownership in the first
#   place.
# - The AccessOS.prod <version> is the Access OS image version
#   (AccessOS.kiwi's <version>, currently the 0.1 stage
#   placeholder), not a Tumbleweed snapshot date: the model
#   packages bake in their snapshot because OBS's product builder
#   rebuilds them per snapshot, while this package is a static
#   OBS package. The two version fields move together when the
#   versioning scheme (BUILD-NOTES.md open item 9) is settled.
#   One deliberate deviation from Aeon.prod: <vendor> is
#   "Access OS", not "openSUSE" — Aeon is an openSUSE project
#   product, Access OS is independent — and the cpeid follows
#   the vendor (cpe:/o:access_os:accessos:0.1).

%prep
%autosetup -n %{name}-%{version}

%build
# Nothing to build - static assets.

%install
install -Dm0644 os-release %{buildroot}%{_prefix}/lib/os-release
# /etc/os-release is a symlink to ../usr/lib/os-release, exactly as
# openSUSE-release and Aeon-release ship it.
install -d %{buildroot}%{_sysconfdir}
ln -s ../usr/lib/os-release %{buildroot}%{_sysconfdir}/os-release
install -Dm0644 AccessOS.prod %{buildroot}%{_sysconfdir}/products.d/AccessOS.prod
# Access OS's own zypp vendor configuration (decision by Alek
# 2026-12-21; BUILD-NOTES.md open item 7). openSUSE-release ships
# /etc/zypp/vendors.d/00-openSUSE.conf with the group
# "openSUSE,obs://build.opensuse.org/openSUSE:Factory,SUSE,
# SUSE LLC <https://www.suse.com/>"; since this package replaces
# openSUSE-release, Access OS carries its own file under its own
# name (00-AccessOS.conf - a different path, so the two files
# cannot file-conflict even transiently, and the
# Conflicts: distribution-release above keeps openSUSE-release
# from being co-installed anyway). The [main] group mirrors
# openSUSE's and adds obs://build.opensuse.org/home:Boo15mario -
# the exact Vendor string OBS stamps on packages built in
# home:Boo15mario:AccessOS (verified in the published 1.0 repo
# metadata; OBS uses the home project, not the subproject path)
# - so zypper treats Access OS and openSUSE packages as one
# vendor family. The Cisco openh264 repo needs no entry: every
# package in it carries "openSUSE" or the Factory OBS string,
# both already in [main] (verified in its repo metadata).
# Packman is deliberately NOT merged into [main]: its strings
# (http://packman.links2linux.de, and "Packman" on rpmkey-packman;
# verified in Packman Essentials metadata) form their own group,
# so Packman builds stay sticky among themselves while switching
# a package between openSUSE and Packman remains an explicit,
# solver-visible vendor change - the posture upstream Packman
# documents - instead of a silent flip in either direction on a
# plain dup. Repo priority (90 in the tree) already expresses
# preference where the tree wants Packman builds.
install -Dm0644 vendors.d/00-AccessOS.conf %{buildroot}%{_sysconfdir}/zypp/vendors.d/00-AccessOS.conf
# Login banners and motd (staged 2026-12-21; BUILD-NOTES.md open
# item 7). openSUSE-release ships /etc/issue.net,
# /usr/lib/issue.d/{10-openSUSE,70-network,90-openSUSE}.issue and
# /usr/lib/motd.d/welcome; since this package replaces it, Access
# OS ships its own versions of these plain-text branding files.
# The derivative precedent is split: Aeon-release ships none of
# them, while Kalpa-release and MicroOS-release ship exactly the
# issue.d trio (renamed *-OS.issue) and neither issue.net nor
# motd.d. Access OS follows Kalpa/MicroOS for issue.d and also
# covers issue.net and motd.d/welcome, so the standard paths
# carry Access OS identity instead of being absent. Contents:
# - issue.d/10-AccessOS.issue: the agetty console banner, shaped
#   like Kalpa's 10-OS.issue (blank line, welcome, blank line);
#   the agetty escapes \r (kernel release) and \l (tty) are kept
#   verbatim from openSUSE's 10-openSUSE.issue.
# - issue.d/70-network.issue: byte-identical to openSUSE's and
#   Kalpa's - it is purely functional (the \a escape expands to
#   all IP addresses), carries no branding, and sits at the same
#   path in every release package; the Conflicts:
#   distribution-release above is what keeps the copies apart.
# - issue.d/90-AccessOS.issue: byte-identical spacing (two blank
#   lines) under the Access OS name, like Kalpa's 90-OS.issue.
# - issue.net: the sshd network-login banner (shown only when an
#   admin sets "Banner /etc/issue.net"); openSUSE's carries the
#   snapshot number its product builder bakes in, which a static
#   package cannot, so the Access OS line names the rolling base
#   instead and keeps sshd's %r (kernel release) and %t (tty)
#   escapes.
# - motd.d/welcome: pam_motd's login message - the Access OS
#   tag-line plus the traditional "Have a lot of fun..." line.
install -Dm0644 issue.net %{buildroot}%{_sysconfdir}/issue.net
install -Dm0644 issue.d/10-AccessOS.issue %{buildroot}%{_prefix}/lib/issue.d/10-AccessOS.issue
install -Dm0644 issue.d/70-network.issue %{buildroot}%{_prefix}/lib/issue.d/70-network.issue
install -Dm0644 issue.d/90-AccessOS.issue %{buildroot}%{_prefix}/lib/issue.d/90-AccessOS.issue
install -Dm0644 motd.d/welcome %{buildroot}%{_prefix}/lib/motd.d/welcome
# Wallpaper payload (staged 2026-12-21; BUILD-NOTES.md open
# item 7). The layout mirrors wallpaper-branding-openSUSE
# 84.87.20240405-5.8 (its file list was read from the real RPM),
# under Access OS names:
# - GNOME: the images under /usr/share/backgrounds/access-os/
#   (wallpaper-dark.png is the path the artwork repo's
#   default.nix installs it under) plus the
#   gnome-background-properties XML. The default entry pairs the
#   generated light twin (wallpaper-light.png, <filename>) with
#   the artwork repo's dark original (wallpaper-dark.png,
#   <filename-dark>); the three generated designs (Sound Rings
#   and Braille Dots dark, Waveform light) are single-variant
#   entries with the same file in both slots, the way GNOME
#   expects a wallpaper with no separate variant.
# - Plasma: the wallpaper package dir AccessOSdefault/ with
#   metadata.json, a screenshot (the dark image), contents/
#   images/default.png (the light twin) and default-dark.png
#   (the dark original) — the light/dark pairing
#   wallpaper-branding-openSUSE uses — and the resolution-named
#   symlink 1920x1080.png -> default.png (the source images'
#   real resolution; openSUSE's is 1920x1200).
# - The /usr/share/wallpapers/default.png symlink chain:
#   default.png -> AccessOS.png -> AccessOSdefault/contents/
#   images/default.png, plus the Hidden default.png.desktop
#   marker, exactly as openSUSE chains default.png ->
#   openSUSEtumbleweed.png -> its package dir. openSUSE's extra
#   SLEdefault symlink is a SUSE product-line compatibility name
#   and is deliberately not mirrored.
# The dark source image is assets/wallpaper-dark.png from
# Boo15mario/access-os-artwork (1920x1080 PNG, MIT — see the
# License comment at the top of this spec), kept pristine in the
# tarball as wallpapers/wallpaper-dark.png. The other four
# wallpapers were generated for Access OS on 2026-12-21 at
# Alek's direction (also MIT): wallpaper-light.png is the dark
# original's light twin, and wallpaper-sound-rings.png,
# wallpaper-braille-dots.png and wallpaper-waveform.png are
# additional designs in the same emblem family. The Plasma
# screenshot is the dark image, as before.
install -Dm0644 wallpapers/wallpaper-dark.png %{buildroot}%{_datadir}/backgrounds/access-os/wallpaper-dark.png
install -Dm0644 wallpapers/wallpaper-light.png %{buildroot}%{_datadir}/backgrounds/access-os/wallpaper-light.png
install -Dm0644 wallpapers/wallpaper-sound-rings.png %{buildroot}%{_datadir}/backgrounds/access-os/wallpaper-sound-rings.png
install -Dm0644 wallpapers/wallpaper-braille-dots.png %{buildroot}%{_datadir}/backgrounds/access-os/wallpaper-braille-dots.png
install -Dm0644 wallpapers/wallpaper-waveform.png %{buildroot}%{_datadir}/backgrounds/access-os/wallpaper-waveform.png
install -Dm0644 wallpapers/access-os.xml %{buildroot}%{_datadir}/gnome-background-properties/access-os.xml
install -Dm0644 wallpapers/AccessOSdefault/metadata.json %{buildroot}%{_datadir}/wallpapers/AccessOSdefault/metadata.json
install -Dm0644 wallpapers/wallpaper-dark.png %{buildroot}%{_datadir}/wallpapers/AccessOSdefault/screenshot.png
install -Dm0644 wallpapers/wallpaper-light.png %{buildroot}%{_datadir}/wallpapers/AccessOSdefault/contents/images/default.png
install -Dm0644 wallpapers/wallpaper-dark.png %{buildroot}%{_datadir}/wallpapers/AccessOSdefault/contents/images/default-dark.png
ln -s default.png %{buildroot}%{_datadir}/wallpapers/AccessOSdefault/contents/images/1920x1080.png
ln -s AccessOSdefault/contents/images/default.png %{buildroot}%{_datadir}/wallpapers/AccessOS.png
ln -s AccessOS.png %{buildroot}%{_datadir}/wallpapers/default.png
install -Dm0644 wallpapers/default.png.desktop %{buildroot}%{_datadir}/wallpapers/default.png.desktop
install -Dm0644 NOTICE %{buildroot}%{_datadir}/%{name}/NOTICE
install -Dm0644 logos/access-os-logo.svg %{buildroot}%{_datadir}/%{name}/logos/access-os-logo.svg
install -Dm0644 logos/access-os-icon.svg %{buildroot}%{_datadir}/%{name}/logos/access-os-icon.svg

%post
# Access OS is a base product, link it properly. Aeon-release's
# pattern: claim /etc/products.d/baseproduct only if nothing else
# has, instead of shipping the symlink as a file the way
# openSUSE-release does — a shipped symlink would file-conflict
# with any other release package present during the transition.
if [ ! -e /etc/products.d/baseproduct ]; then
    ln -sf AccessOS.prod /etc/products.d/baseproduct
fi

%files
%license LICENSE
%doc README.md
%{_prefix}/lib/os-release
%{_sysconfdir}/os-release
%dir %{_sysconfdir}/products.d
%{_sysconfdir}/products.d/AccessOS.prod
%dir %{_sysconfdir}/zypp
%dir %{_sysconfdir}/zypp/vendors.d
%{_sysconfdir}/zypp/vendors.d/00-AccessOS.conf
%{_sysconfdir}/issue.net
%dir %{_prefix}/lib/issue.d
%{_prefix}/lib/issue.d/10-AccessOS.issue
%{_prefix}/lib/issue.d/70-network.issue
%{_prefix}/lib/issue.d/90-AccessOS.issue
%{_prefix}/lib/motd.d/welcome
%dir %{_datadir}/backgrounds
%dir %{_datadir}/backgrounds/access-os
%{_datadir}/backgrounds/access-os/wallpaper-dark.png
%{_datadir}/backgrounds/access-os/wallpaper-light.png
%{_datadir}/backgrounds/access-os/wallpaper-sound-rings.png
%{_datadir}/backgrounds/access-os/wallpaper-braille-dots.png
%{_datadir}/backgrounds/access-os/wallpaper-waveform.png
%dir %{_datadir}/gnome-background-properties
%{_datadir}/gnome-background-properties/access-os.xml
%dir %{_datadir}/wallpapers
%dir %{_datadir}/wallpapers/AccessOSdefault
%dir %{_datadir}/wallpapers/AccessOSdefault/contents
%dir %{_datadir}/wallpapers/AccessOSdefault/contents/images
%{_datadir}/wallpapers/AccessOSdefault/metadata.json
%{_datadir}/wallpapers/AccessOSdefault/screenshot.png
%{_datadir}/wallpapers/AccessOSdefault/contents/images/default.png
%{_datadir}/wallpapers/AccessOSdefault/contents/images/default-dark.png
%{_datadir}/wallpapers/AccessOSdefault/contents/images/1920x1080.png
%{_datadir}/wallpapers/AccessOS.png
%{_datadir}/wallpapers/default.png
%{_datadir}/wallpapers/default.png.desktop
%{_datadir}/%{name}/

%changelog
# Generate real entries with `osc vc` once the package exists in OBS.
* Mon Dec 21 2026 Boo15mario - 1.1-1
- Own the five payload parent directories the OBS post-build
  filelist check flagged as "directories not owned by a
  package": /etc/zypp, /etc/zypp/vendors.d,
  /usr/share/backgrounds,
  /usr/share/gnome-background-properties and
  /usr/share/wallpapers (%dir entries in %files). The 1.1 RPM
  compiled on OBS but failed that check, which local rpmbuild
  does not run. Spec-only fix; the source tarball is unchanged.
- Become the distribution-release replacement (route (a) in
  BUILD-NOTES.md open item 7, decided by Alek 2026-12-21):
  Provides/Conflicts distribution-release in the Aeon-release
  form, ship AccessOS.prod plus the /etc/os-release symlink, and
  claim /etc/products.d/baseproduct from %post the way
  Aeon-release does. The KIWI tree now ignores openSUSE-release;
  repo plumbing survives via the separate
  openSUSE-repos-Tumbleweed package, named explicitly in the
  tree.
- Own os-release outright: install it at /usr/lib/os-release (the
  path openSUSE's *-release packages use) instead of a reference
  copy under /usr/share/access-os-branding/. The KIWI tree's
  config.sh no longer writes os-release; this package is the
  single owner (decision by Alek, 2026-12-21). The os-release
  content itself is unchanged.
- Ship Access OS's own zypp vendor configuration,
  /etc/zypp/vendors.d/00-AccessOS.conf (decision by Alek,
  2026-12-21): the [main] group mirrors openSUSE-release's
  00-openSUSE.conf and adds the OBS vendor string of
  home:Boo15mario:AccessOS, obs://build.opensuse.org/home:Boo15mario;
  Packman's vendor strings form their own group so vendor
  switches to or from Packman stay explicit.
- Ship Access OS login banners and motd in place of
  openSUSE-release's (BUILD-NOTES.md open item 7): issue.d trio
  on the Kalpa/MicroOS pattern (10-AccessOS.issue with the
  agetty \r/\l escapes kept, 70-network.issue byte-identical -
  it is the functional all-IP-addresses escape, not branding -
  and 90-AccessOS.issue spacing), plus /etc/issue.net with
  sshd's %r/%t escapes and an Access OS motd.d/welcome. YaST's
  /etc/YaST2/control.xml is deliberately NOT shipped: it is the
  YaST installer's workflow/proposal control file, no Access OS
  install path consumes it, and Aeon/Kalpa/MicroOS ship none.
- Ship the wallpaper payload (BUILD-NOTES.md open item 7):
  Provides wallpaper-branding = 84.87.20240405 with the family
  self-conflict, and the layout of wallpaper-branding-openSUSE
  mirrored under Access OS names — GNOME backgrounds dir plus
  gnome-background-properties XML, the Plasma AccessOSdefault
  package dir, and the /usr/share/wallpapers/default.png
  symlink chain. The original artwork is
  assets/wallpaper-dark.png from Boo15mario/access-os-artwork.
- Add four generated wallpapers (generated for Access OS on
  2026-12-21 at Alek's direction; MIT like the rest of the
  artwork): wallpaper-light.png, the dark original's light
  twin, now paired with it as the default entry's light image
  in the GNOME XML and as the Plasma default.png (dark stays
  default-dark.png); and three additional designs in the GNOME
  backgrounds set — "Access OS Sound Rings" and "Access OS
  Braille Dots" (dark) and "Access OS Waveform" (light). The
  Braille Dots dot field spells "Access OS" in real Braille
  (revision directed by Alek, 2026-12-21).
- License is MIT, not CC0-1.0 (decision by Alek, 2026-12-21):
  the artwork repo declares MIT in its default.nix meta and
  that declaration wins. The tarball LICENSE carries the MIT
  text.
* Sun Dec 20 2026 Boo15mario - 1.0-1
- Initial Tumbleweed packaging, adapted from the Fedora spec:
  os-release identity, legal notice, logos.
