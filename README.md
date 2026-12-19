# Ora

Ora reads your aura. Hold your MacBook's notch, a glossy drop falls out of it into the page, your face is read and your aura orb fills.

Try it in the browser: https://ora-aura.vercel.app

This repo is the Claude Code plugin that installs the notch app.

## Install

In Claude Code:

```
/plugin marketplace add jazlynnkurni/ora
/plugin install ora@ora
```

Then type `/ora`. Claude builds the app on your Mac, puts it in `~/Applications/Ora.app` and opens it, which opens the Ora page. Press and hold the notch.

## Needs

- A Mac with a notch.
- Apple's command line tools (`xcode-select --install`).

## What it does on your Mac

- Builds and ad-hoc signs the app from the source in `skills/ora/app`. Nothing else is downloaded.
- Listens on `ws://localhost:7531`, this Mac only, so the open page knows when the notch is held.
- The camera picture is read in your browser and never leaves your Mac.

## Uninstall

Quit Ora from the circle in the menu bar, then:

```
rm -rf ~/Applications/Ora.app
defaults delete com.jazlynnkurni.ora
/plugin uninstall ora@ora
```
