# 2FA — a native Mac menu bar authenticator

A lightweight macOS menu bar app that stores your 2FA (TOTP) codes and
rotates them every 30 seconds in sync with the server — the same way Google
Authenticator or Authy does. Add accounts by scanning a QR code with your
camera or uploading a QR image, then click any code in the menu bar to copy
it to your clipboard.

## Why you have to build it yourself

This was built for you as real Swift/SwiftUI source code, but it must be
compiled on an actual Mac — Apple's frameworks (SwiftUI, AVFoundation,
CryptoKit, Vision, the Keychain) don't exist outside macOS, so it can't be
built or tested in this sandbox. The steps below take about a minute.

## What you need

- A Mac running macOS 13 (Ventura) or later.
- Xcode Command Line Tools. If you don't already have them, open Terminal
  and run:

  ```
  xcode-select --install
  ```

## Build it

1. Open Terminal and `cd` into this folder (the one with `Package.swift`).
2. Run:

   ```
   ./build.sh
   ```

3. That produces `2FA.app` right in this folder. Drag it into
   `/Applications`.
4. Double-click `2FA.app`. A "2FA" label appears in your menu bar — click it
   to open the dropdown.

The first time you scan a QR code, macOS will ask for camera permission —
approve it in the prompt (or later in System Settings → Privacy & Security →
Camera).

> If Gatekeeper complains the first time you open it ("cannot be opened
> because the developer cannot be verified"), right-click `2FA.app` → Open,
> then confirm. This only happens once, and only because the app is signed
> with your own machine's ad-hoc signature rather than a paid Apple
> Developer certificate.

## Using it

- **Add Account…** — scan a QR code live with your camera, upload an image
  containing one (screenshot, exported file, etc.), drag-select a region of
  your screen (just like ⌘⇧4) to grab a QR code showing anywhere on your
  display, or type in a secret key by hand.
- **Click any account's code** in the dropdown to copy it to your
  clipboard — the row flashes "Copied" for a second.
- **Preferences…** — rename, reorder, or remove accounts.
- **Quit 2FA** — closes the app. It won't relaunch automatically; reopen
  `2FA.app` from `/Applications` (or Spotlight) whenever you want it back.

## How it works, and why it's safe

- Codes are computed entirely on your Mac using the standard TOTP algorithm
  (RFC 6238) — the exact same math the server runs. Nothing is ever sent
  over the network; the app doesn't even request network access.
- Each account's secret key is stored in the macOS **Keychain**, not in a
  plain file. Only non-secret info (labels, issuer names, order) lives in a
  small JSON file at `~/Library/Application Support/TwoFA/accounts.json`.
- Removing an account deletes its Keychain entry too.

## Rebuilding after making changes

Re-run `./build.sh` any time — it rebuilds the binary and re-assembles
`2FA.app` from scratch.

## Known limitations / good next steps

- No "launch at login" toggle yet — add `2FA.app` to
  System Settings → General → Login Items if you want it to start
  automatically.
- No backup/export of accounts. If you need to move to a new Mac, you'll
  need to re-scan each account's original QR code (most services can
  regenerate/show it again from their security settings).

## App icon

`Resources/AppIcon.iconset` holds the padlock icon at every size macOS
needs. `./build.sh` compiles it into `AppIcon.icns` and embeds it
automatically — no extra steps required. Since this is a menu-bar-only
(`LSUIElement`) app it won't show up in the Dock, but you'll see it in
Finder, Spotlight, and the Get Info panel. To change it, replace the PNGs
in `Resources/AppIcon.iconset` (keep the same file names/sizes) and rebuild.
