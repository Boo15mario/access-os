# Kokoro voice (linux-tts / sd_audiocpp) — opt-in

Access OS ships Piper as the Speech Dispatcher default: config.sh in
the Fedora KIWI tree registers the `piper` module and sets
`DefaultModule piper`, and that stays true for every image, including
ones built with the Kokoro profiles below. The Kokoro voice is an
option a user turns on, never a replacement default.

## What it is

[linux-tts](https://github.com/gtubolcev/linux-tts) (GPL-3.0) plugs
local neural voices into Speech Dispatcher through its `sd_audiocpp`
module: the speech models of audio.cpp in GGUF form, running locally
on the CPU or through Vulkan on the GPU. The model package
`audiocpp-tts-model-kokoro-mul` (Apache-2.0 data, ~165 MB) is the
Kokoro-82M v1.0 model with 41 voices — American and British English,
Spanish, French, Hindi, Italian and Brazilian Portuguese.

Fedora packaging lives in
[access-copr](https://github.com/Boo15mario/access-copr) (linux-tts,
libaudiocpp-tts, linux-tts-espeak, libzyphra-textnorm-tts,
audiocpp-tts-model-kokoro-mul) and reaches images through the
`copr-boo15mario-access-os` repository already defined in
`repositories/custom.xml`. The private stack (audio.cpp library,
espeak-ng snapshot, textnorm library) installs under
`/usr/lib64/linux-tts/` and replaces no distribution packages.

## Building an image with it

`teams/kokoro.xml` (included from `Fedora.kiwi`) defines two opt-in
profiles on top of the Workstation ones:

- `Workstation-Kokoro-Live`
- `Workstation-Kokoro-Disk`

Build with one of them instead of the plain profile, e.g.
`kiwi-ng --profile=Workstation-Kokoro-Live …`. The profiles only add
the two packages above (dependencies pull the rest); every other
profile builds exactly as before. On an installed system the same
result is one command: `sudo dnf install linux-tts
audiocpp-tts-model-kokoro-mul`.

## Switching to the Kokoro voice (per user)

Installing the packages registers nothing and changes no default.
To use the voice, point your own Speech Dispatcher configuration at
the module. Create `~/.config/speech-dispatcher/speechd.conf` with:

    AddModule "audiocpp" "sd_audiocpp" "audiocpp.conf"
    DefaultModule audiocpp

and restart Speech Dispatcher (log out and back in, or
`spd-say --help` once — Speech Dispatcher restarts per session).
Module settings (voice, model directory, idle unload, Vulkan via
the `audiocpp-vulkan-rs` synthesizer) are documented in
`/etc/speech-dispatcher/modules/audiocpp.conf`. In Orca you can
instead pick the "audiocpp" synthesizer in the voice settings and
leave the system default alone.

## Switching back

Change `DefaultModule audiocpp` back to `DefaultModule piper` (or
delete the per-user `speechd.conf`): the system configuration from
config.sh — Piper default, espeak-ng fallback — is untouched, so
the stock Access OS speech setup returns exactly as shipped.
Removing the packages (`sudo dnf remove linux-tts
audiocpp-tts-model-kokoro-mul`) is equally safe for the same reason.

## Proof status

The pipeline was verified before packaging (Dec 23, 2026, Fedora
guest): through sd_audiocpp + Kokoro, both spd-say and Orca's own
speech produced non-silent, text-matching captured audio, and the
Piper path still worked after switching back. Speech quality itself
is not ear-verifiable in a headless guest; the capture-level result
is what is claimed.
