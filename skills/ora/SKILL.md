---
name: ora
description: Installs Ora on this Mac and opens it. The real MacBook notch becomes the button for the vibe check website - hold the notch, a glossy drop falls out of it into the page, your face is read and your aura orb fills. Use when the user says "ora", "install ora", "vibe check", "the notch thing" or "aura orb".
---

# Ora

Ora is a small Mac app plus a website (https://ora-aura.vercel.app). The app turns the MacBook notch
into a button; the website does everything else (the face scan, the aura orb,
the result). The notch only works while the Ora page is open in the
browser. Opening the app opens the page.

## Install and open

Run the install script in this skill's own folder, the base directory shown
when this skill loaded (not the user's project folder):

```bash
zsh "<this skill's folder>/scripts/install.sh"
```

It takes about a minute the first time. It builds the app on this Mac, puts it
in `~/Applications/Ora.app`, and opens it, which opens Ora in the browser.

- If it prints `NEEDS_XCODE_TOOLS`, the Mac is missing Apple's command line
  tools. Ask the user to run `xcode-select --install` themselves and accept
  the dialog, then run the install script again. Never run it with sudo.
- If it prints `NOT_A_MAC`, tell the user Ora only runs on a Mac.
- On `INSTALLED`, tell the user, in a sentence or two:
  - Ora just opened in their browser;
  - press and hold the notch at the top of the screen;
  - the browser asks for the camera the first time, and the picture is read
    on their Mac only;
  - the circle in the menu bar opens it again or quits it.

## What it does on the Mac

- Builds and ad-hoc signs the app locally, nothing is downloaded but the
  Swift build itself.
- Listens on `ws://localhost:7531`, this Mac only, so the open page knows
  when the notch is held.
- Shows a see-through window over the notch. Clicks pass through it unless
  the Ora page is open and the pointer is on the notch.

## Uninstall

Quit it from the menu bar circle, then:

```bash
rm -rf ~/Applications/Ora.app
```

```bash
defaults delete com.jazlynnkurni.ora
```
