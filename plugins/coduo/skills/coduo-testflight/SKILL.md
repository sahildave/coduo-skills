---
name: coduo-testflight
description: Set up TestFlight the same way for every Coduo iOS and macOS app with one script and no agent. Use when an app first goes to TestFlight, when a build is stuck at "Missing Compliance", or when a team member can't see a build.
disable-model-invocation: true
---

# Coduo TestFlight

Every Coduo app uses the same TestFlight setup. `scripts/testflight-setup` (next to this file)
applies it to one app. It only adds what is missing, so it is safe to run again after every upload.

## The standard

- One internal group per app, named `Internal`, with access to all builds and feedback on.
  TestFlight groups belong to one app: a new app needs its own.
- Every App Store Connect user is a tester in that group. Internal testers get each build
  as soon as it finishes processing, with no Beta App Review.
- No external groups or public links unless the owner asks for one.
- Every app declares no non-exempt encryption (it uses HTTPS only): the iOS and macOS
  `Info.plist` set `ITSAppUsesNonExemptEncryption` to `<false/>`. Without it each build waits
  at "Missing Compliance" until someone answers by hand. The script answers it for any build
  already stuck there.

## Run it

```bash
~/.agents/skills/coduo-testflight/scripts/testflight-setup <app id>
```

The app id is the number in the App Store Connect URL (`asc apps list` prints it). `asc` must
already be signed in. To sign it in through a wrapper, pass the wrapper as `ASC`:

```bash
ASC=scripts/asc ~/.agents/skills/coduo-testflight/scripts/testflight-setup 6839932098
```

A new team member: add them as an App Store Connect user first, then run the script for each app.
