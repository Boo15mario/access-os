# Kokoro speech on Access OS (Tumbleweed edition) — opt-in

**Piper remains Access OS's default speech engine.** Kokoro is an optional
alternative through the linux-tts `sd_audiocpp` Speech Dispatcher module.
Installing it, or selecting its image profile, does not switch speech engines.
Keep Piper installed so you can return to it.

## Install the optional payload

Once both packages are published for `openSUSE_Tumbleweed` in
`home:Boo15mario:AccessOS`, installed Access OS systems can use their existing
`obs-boo15mario-access-os` repository:

```sh
sudo zypper refresh obs-boo15mario-access-os
sudo zypper install linux-tts audiocpp-tts-model-kokoro-mul
```

- `linux-tts`: the audiocpp module and private libraries under
  `/usr/lib/linux-tts/`; module configuration is
  `/etc/speech-dispatcher/modules/audiocpp.conf`. No distro libraries are replaced.
- `audiocpp-tts-model-kokoro-mul`: the separate Apache-2.0 Kokoro GGUF model
  package (approximately 145 MB of model data).

Check the installed files before changing a working speech setup:

```sh
rpm -ql linux-tts
rpm -ql audiocpp-tts-model-kokoro-mul
test -x /usr/lib/linux-tts/sd_audiocpp
test -r /etc/speech-dispatcher/modules/audiocpp.conf
```

If a package is unavailable or either file check fails, stop and keep Piper;
this guide does not imply that an OBS build has published or passed testing.
Use the packaged `audiocpp.conf`, which supplies the private data paths; do not
replace it with an unmodified upstream sample with different installation paths.

### For image builders

`teams/desktop.xml` declares the optional **`Kokoro`** KIWI profile, following
the `Waydroid` pattern. Add it explicitly alongside `Desktop-Live`, for example
with `kiwi-ng --profile Desktop-Live --profile Kokoro ...` in your usual KIWI
build invocation. The profile adds only `linux-tts` and
`audiocpp-tts-model-kokoro-mul`; their RPM dependencies are resolved normally.
Neither `Desktop-Live` nor its required profiles selects `Kokoro`. The default
package list and `config.sh` Piper setup remain unchanged. Profile selection
adds payload only: users still activate audiocpp below. The CLI installer's
standard `Desktop-Live` selection likewise does not include this optional set;
install it separately after installation if needed.

## Activate audiocpp for your user

Do this from your normal desktop account, not a root shell. Restarting Speech
Dispatcher interrupts speech: have another accessible terminal or assistance
available. These instructions change only your user's configuration, not the
system-wide Piper default.

1. Preserve your existing user configuration and create a user `speechd.conf`
   from the system configuration only if you do not already have one:

   ```sh
   confdir="${XDG_CONFIG_HOME:-$HOME/.config}/speech-dispatcher"
   mkdir -p "$confdir"
   backup=$(mktemp -d "$confdir/before-kokoro.XXXXXX")
   if [ -f "$confdir/speechd.conf" ]; then
       cp -a "$confdir/speechd.conf" "$backup/speechd.conf"
   else
       cp /etc/speech-dispatcher/speechd.conf "$confdir/speechd.conf"
   fi
   printf 'Backup directory: %s\nUser configuration: %s\n' "$backup" "$confdir/speechd.conf"
   ```

   Keep the printed backup directory name. If any command fails, stop rather
   than editing a missing or incomplete configuration.

2. Open that user `speechd.conf` in your text editor. Add this registration,
   or replace an existing active registration with the same module name:

   ```text
   AddModule "audiocpp" "/usr/lib/linux-tts/sd_audiocpp" "/etc/speech-dispatcher/modules/audiocpp.conf"
   ```

   The absolute executable path is intentional: this is the private linux-tts
   module, not a replacement in the distro's module directory. Keep the existing
   Piper registration:

   ```text
   AddModule "piper" "sd_generic" "piper.conf"
   ```

   Replace the active top-level `DefaultModule piper` (or whichever module you
   previously selected) with **one** active line:

   ```text
   DefaultModule audiocpp
   ```

   Do not merely append a second default. Check for application-specific
   `BeginClient` sections that override `DefaultModule`; an explicit client
   choice takes precedence. Leave the packaged audiocpp configuration unchanged
   for normal use.

3. Restart your user's Speech Dispatcher, then send an explicit English test:

   ```sh
   speech-dispatcher --kill
   spd-say -w -o audiocpp -l en "Kokoro is the optional speech engine."
   spd-say -w -l en "This uses my configured default speech engine."
   ```

   Run these as the desktop user. The next client normally autospawns Speech
   Dispatcher; if your session manages it through a user service, restart that
   service instead. The first synthesis may take longer while the model loads.
   A successful `spd-say` exit alone does not prove audible or intelligible speech.

4. In Orca's preferences, select the Speech Dispatcher speech system and the
   **audiocpp** synthesizer, then an English voice offered by the module. Orca
   can explicitly select a synthesizer independently of `DefaultModule`; changing
   the latter alone need not change an existing Orca voice profile. Save and
   restart Orca if necessary. Keep a way to restore the previous settings.

## Return to Piper

1. In your user `speechd.conf`, replace the top-level default with:

   ```text
   DefaultModule piper
   ```

   Keep `AddModule "piper" "sd_generic" "piper.conf"` registered and correct any
   application-specific default overrides you changed. Leaving audiocpp registered
   is harmless; it no longer supplies the default voice.
2. Set Orca's synthesizer back to **piper** and its previous English voice.
3. Restart your user's Speech Dispatcher as above, then check both paths:

   ```sh
   spd-say -w -o piper -l en "Piper is still available."
   spd-say -w -l en "Piper is my default again."
   ```

If you need your exact pre-change configuration instead, restore
`speechd.conf` from the backup directory you recorded (when one existed), or
remove only the user `speechd.conf` created by this procedure if there was none
before. Then restart your user's Speech Dispatcher. This restores your previous
configuration, which may have differed from the Access OS Piper default.

Only after restoring speech, optionally remove the payload:

```sh
sudo zypper remove linux-tts audiocpp-tts-model-kokoro-mul
```

Do not remove `piper-tts` or `piper-voice-en-us`.

## Verification boundary

This change wires an optional package profile and documents activation; it is
not an image-build result, Tumbleweed runtime test, or listening test. Package
build/publish status and disposable-guest capture results must be reported
separately. For pipeline evidence, upstream v0.1.2 supports `AudioCopyDir` in
`audiocpp.conf`, producing paired `outputN.wav` and `outputN.txt` files. Use a
private user-owned directory and a disposable test configuration, check duration
and nonzero RMS against the recorded text, then remove the capture setting.
Captures contain spoken content; leave capture off for normal use. Non-silence
alone does not prove text accuracy or accessibility quality.
