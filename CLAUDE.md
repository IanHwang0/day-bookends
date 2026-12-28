# Day Bookends (JihuNotch)
macOS notch app: full-screen good morning and good night, bedtime reminder. Goal and milestones are in `SPEC.md`. Where we are is in `PROGRESS.md` (read only "Current status").

## Commands
- Check before saying done: `bash scripts/check.sh` (both test suites and a secret scan)
- One package: `DayBookends/scripts/test.sh` or `NotchApp/scripts/test.sh`; add `--filter <name>` for one test
- Build the app: `NotchApp/scripts/bundle.sh` (replaces `NotchApp/dist/Day Bookends.app`; the owner may be running it, so ask first)

- Release: push a tag, or publish a GitHub release, such as `v0.1.0` (same version as in `NotchApp/scripts/bundle.sh`); `.github/workflows/build.yml` tests, builds and publishes the zip. Ask first

## Conventions
- No Xcode here, only the Command Line Tools. Plain `swift test` fails to find Swift Testing: use the scripts.
- `DayBookendsCore` and `NotchCore` hold pure logic with tests. Windows and views live in `DayBookends` and `NotchShell`.
- A new notch feature implements `NotchModule`.
- The app name is one line: `NotchApp/Sources/NotchShell/AppIdentity.swift`.
- User-facing text is Korean. Code comments and commits are English.
- One milestone per session. End with the check passing, `PROGRESS.md` updated and a commit.

## Don't
- Don't write to `~/Dev/streak-widget` (ani-plan). This app only reads its files, and moving that folder may break the link.
- Don't let the notch take keyboard focus, show over full-screen apps, or run timers while idle.
- Don't draw Korean with `PenScript` (a-z only). Other names go in the plain line below.
- Don't trigger real sleep, lock or shutdown without asking.
- Don't push, or add third-party code, without asking.
