<!-- SPDX-FileCopyrightText: 2026 Stare contributors -->
<!-- SPDX-License-Identifier: GPL-3.0-or-later -->

<div align="center">

<img src="packaging/gui/com.gundulabs.Gaze.svg" alt="Stare icon" width="120" />

# Stare

**Face or password, whichever is first**

</div>

---

Stare is [Gaze](https://github.com/GunduLabs/gaze), the face authentication for
Linux, tuned so that your face and your password are a plain OR. Both run at
the same time everywhere, and whichever succeeds first unlocks at once.

## What Stare changes

| | Gaze | Stare |
|---|---|---|
| Lock screen after a typed password | Waits until queued face messages ("Hold still...", "Face not recognized...") and earlier errors have been shown | Unlocks at once and cancels the face scan |
| `sudo`, `su` in a terminal | Face first, then the password (sequential) | Face and password at the same time (with the system install) |
| App icon | Gaze's scanner tile | An orange face glyph |
| Daemon, PAM module, CLI, settings app | Gaze | Unchanged |

Binaries, the PAM module, the D-Bus name, the extension UUID
(`gaze@gundulabs.com`) and the package names are still Gaze's, so Stare works
with an installed Gaze and the [Gaze documentation](https://gaze.gundulabs.com)
applies as is. Stare is based on Gaze 0.5.2.

Only informational notices from the password check, such as a password about
to expire, are still shown before the lock screen goes away.

## Install

Stare needs GNOME Shell 45 to 51 and a working Gaze 0.5.2 install, including
Gaze's GNOME extension. See [Gaze's installation guide](https://gaze.gundulabs.com/guide/installation).

### System install (recommended)

```bash
sudo scripts/stare-install.sh system
```

This:

- replaces the extension in `/usr/share/gnome-shell/extensions/gaze@gundulabs.com`
  for every user and the login screen, keeping Gaze's copy in `/var/lib/stare`
  so it can be put back;
- switches Gaze from sequential to simultaneous mode (`pam_gaze.so simultaneous`)
  through `pam-auth-update`, so in a terminal you can type the password while the
  camera looks. Nothing else in the PAM stack changes.

Log out and back in, or reboot for the login screen. To undo it:

```bash
sudo scripts/stare-install.sh system-uninstall
```

### User install

Without root, for your own lock screen and password dialogs only:

```bash
scripts/stare-install.sh
```

Then log out and back in. To remove it: `scripts/stare-install.sh uninstall`.

### Gaze updates

A Gaze package upgrade puts Gaze's own extension back. Update Stare to the same
Gaze version and run the system install again. To pick up a new Gaze release:

```bash
git fetch upstream --tags
git merge v<version>
```

## Development

Stare's change to Gaze's extension is in the `finish` override of
`integrations/gnome-shell/extension.js`. The tests run the extension against the
real GNOME Shell 45 to 51 authentication code:

```bash
node scripts/test-gnome.mjs
```

## Credits and license

- [Gaze](https://github.com/GunduLabs/gaze) by Gundu Labs, GPL-3.0-or-later. Everything that authenticates you is theirs.
- [Glance](https://github.com/jonnyoo/glance) by Jonathan Zhou, MIT. The app icon recolours its face glyph.

Stare is licensed under GPL-3.0-or-later. See [LICENSE](LICENSE) and
[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Face authentication with an ordinary webcam is a convenience, not a security
upgrade, so keep your password as the fallback.
