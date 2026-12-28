# Day Bookends: spec

## Goal
A Mac notch app that opens and closes the day beautifully, good enough to sell.

## Who it's for
First the owner, every day. Then Mac users who like small, well-made desktop apps (assumption, not yet tested with buyers).

## How it earns money
Sold as a Mac app. Price, store and launch date are not decided. Selling needs a Developer ID signature and notarization, which cost money: ask first.

## Done means
- [ ] The owner approves the morning screen
- [ ] `DayBookends/README.md` checklist items 3-14 pass on a real Mac (voice, sleep)
- [ ] VoiceOver works in the real app, not only in tests
- [ ] The app has its final name
- [ ] A signed and notarized build opens on another Mac

## Milestones
| # | Milestone | Target date | Status |
| --- | --- | --- | --- |
| 1 | Morning, night and bedtime module | - | Done |
| 2 | Notch app around it: hover, menu, settings, first run | - | Done |
| 3 | Morning redesign: owner's feedback | owner decides | Next |
| 4 | Real-Mac checklist: voice, sleep, VoiceOver | owner decides | Not started |
| 5 | Final name, signing, notarization, price | owner decides | Release script ready, accounts not started |

## Next session: Milestone 3
1. Ask the owner whether to rebuild and open the app; the running one is older than the last wave fix.
2. Collect feedback on the morning screen and change only what was named.
3. Show motion as a video, not a still.
Done when the owner approves the screen and `bash scripts/check.sh` passes.

## Out of scope for now
- App Store version, Windows, iPhone
- Changing ani-plan from here
