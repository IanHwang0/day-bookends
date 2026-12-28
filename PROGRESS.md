# JihuNotch progress

## Current status (2026-12-27)
- **Done:** `DayBookends/` (good morning, good night, bedtime reminder; 188 tests). `NotchApp/`: the notch frame, hover rules, right-click menu, settings, several displays, moon button, first-run name window (35 tests). Both have `scripts/test.sh` and `scripts/bundle.sh`; apps land in `dist/`.
- **Good morning redesign (code done):** original handwriting (`PenScript`, a-z only; other names such as 지후 go in the plain line below), layered 3D waves, stays 20 s (hard limit 28 s, any key closes), today's plan and pet from ani-plan.
- **ani-plan link:** its source is `~/Dev/streak-widget`; we only read its files (`AniPlanLink`, `DayPlan`). Launching JihuNotch also opens ani-plan (can be turned off in settings).
- **Placeholders:** the app is named Day Bookends (2026-12-29; the target, executable and bundle ID stay JihuNotch so saved settings survive), one line in `NotchApp/Sources/NotchShell/AppIdentity.swift`; what it calls the owner is chosen at first run and changed in settings.
- **Checked for real:** the redesign build runs from `NotchApp/dist` since 2026-12-27 (one short look: notch window at x 751, 209 x 41 pt, 0% CPU, no crash report). The owner name was saved as "Jihu" seconds after launch, so the first-run window works. The greeting itself was recorded in a test window with the real plan and pet: letters in order, about 60 updates a second. That screen uses most of one processor core while it is up, with or without the wave glow. Untried in the real app: ani-plan opening at launch (it was already running), hovering and clicking.
- **In progress:** nothing half-edited. The running app in `NotchApp/dist` is older than the last wave fix (smooth glow, back wave lowered so the name stays readable): rebuild with `NotchApp/scripts/bundle.sh` after asking the owner.
- **Next:** owner's feedback on the morning screen, then README checklist items 3-14 (voice, sleep). Codenotch has been quit.
- **Setup (2026-12-28):** `SPEC.md`, `CLAUDE.md`, `scripts/check.sh` and `.claude/` added. Start from "Next session" in `SPEC.md`.
- **Rules:** GitHub repository `IanHwang0/day-bookends`, public with a downloadable 0.1.0 beta since 2026-12-29. Ask before each push and before adding third-party code.

## Notch frame in short
- `NotchCore`: `NotchLayout` (geometry, pill without a notch), `HoverMachine` (0.15 s peek, 0.4 s open, 0.6 s close; no timers while idle).
- `NotchShell`: `NotchModule` is all a feature implements. Its `demand` says: none, hold (stay open), attention (open now), hide (full-screen greeting is up).
- The notch stays out of full-screen apps and never takes keyboard focus.

## History
- 2026-12-27: Repo created (local only), tests ported to Swift Testing, round 1 bug fixes.
- 2026-12-27: Round 2: resource lookup crash in packaged apps, short countdown lettering, settings text.
- 2026-12-27: Round 3: notch app frame with the moon button.
- 2026-12-27: Round 4: bedtime reminder in the notch (off by default; 5-minute snooze, skip tonight, closes itself after 60 s, 3 tries a night); real speech errors are shown; the morning preview no longer opens apps.
- 2026-12-27: Round 5: good night during the morning greeting drops the morning apps; VoiceOver announces both greetings, and how to cancel comes first (not heard with VoiceOver on yet).
- 2026-12-27: Round 6: the morning screen shows the time since good night ("7시간 12분 쉬었어요", 3 to 14 hours only, can be turned off); a second "good night now" cannot run the action twice.
- 2026-12-27: Round 7: listens in Korean when Korean is anywhere in the Mac's language list (this Mac is en-CA, ko-CA and was listening in English); more everyday Korean phrases; the recognizer gets the phrases as hints. Matching is tested on text only, not on a real voice.
- 2026-12-27: Round 8: the notch could stay stuck half open (or open) when a resize ran slow; found through a test that failed about 1 run in 30, now reproduced exactly and fixed. A menu test that depended on test order is fixed too (commit ac902e3 went in with it failing). 100 runs in a row pass.
- 2026-12-27: Round 9: using the Mac again after good night ends the rest, so a late "one more thing" is no longer counted as sleep in the morning. A screen that lights up while locked does not end it.
- 2026-12-27: Round 10: the morning greeting waits while the moon button is listening; a preview can no longer replace a real good night (the Mac then stayed awake) or a real morning greeting (its apps then did not open).
- 2026-12-27: Round 11: with VoiceOver on, the good night countdown is always 10 seconds, so there is time to hear how to cancel (not tried with VoiceOver on yet).
- 2026-12-27: Round 12: understands more everyday sentences ("잘 거예요", "자려고", "자야 돼", "time for bed") and no longer takes "잘 자고 일어났어" or "how did you sleep" for good night. Text only, not a real voice.
- 2026-12-27: Round 13: settings say when a morning app can no longer be found (before, it was skipped silently). Checked in a settings snapshot.
- 2026-12-27: Round 14: with no display connected for a moment, the morning greeting still finishes (before, later greetings stayed blocked until the next sleep) and the overlay appears once a display is back; the morning preview no longer chimes into the listening microphone. Reproduced with fakes, not by unplugging a real display.
- 2026-12-27: Round 15: failure messages are no longer cut off in the notch card (3 lines; checked in before/after pictures), stay 5 to 12 s depending on length instead of always 5 s, and are sent to VoiceOver once (tested with a fake, not heard).
- 2026-12-27: One test run failed with 22 issues while the Mac was very busy. A 4 s main-thread stall reproduced it. The test wait helper now counts turns instead of clock time.
- 2026-12-27: Round 16: when the Mac freezes for more than 3 s during the countdown, good night is still cancelled but now says why (before, it vanished silently). A Mac that really slept stays quiet, told apart by awake time. Tests use a fake clock and passed 6 of 6 runs with a forced 4 s stall. Not tried with a real freeze or a real lid close.
- 2026-12-27: Round 17: "내 말 추가" now refuses words that cannot work or are risky (one Korean syllable such as "자", which also hears "자동차"; words with a negation; words already known) and says why. Added words can be deleted one at a time. List checked in a picture; the red reason line and clicks were not tried on screen. Words added before this round are not rechecked.
- 2026-12-27: Round 18: when sleep or shutdown fails, the record of an earlier good night is put back (before, it was erased, so a later wake that night could count as morning). Reproduced with a failing test first.
- 2026-12-27: Round 19: locking the screen turns the microphone off at once (before, it could listen up to 8 s behind the lock screen). A countdown still goes on. Tested with a simulated lock event only; the real `com.apple.screenIsLocked` notification was not tried.
- 2026-12-27: Round 20: the speech recognizer is held while listening (precaution, no failure was seen; not tried with a real microphone). The current JihuNotch build was launched for 45 s with `--no-greetings`: no crash or console output, 0.00 s of CPU time over 40 idle seconds, about 17 MB. Nothing was clicked, and greetings stayed off.
- 2026-12-27: Round 21: when good night is not understood, the message shows what was heard (last 20 characters) and what to say; silence has its own message. Tested with made-up transcripts, not real speech.
- 2026-12-27: Round 22: that message suggests "good night" when the listening language is English, "잘게" when Korean.
- 2026-12-27: Round 23: a failed shutdown sends the owner to the Automation settings only when macOS refused permission (-1743); other failures show their own message and code. Tested with made-up error reports; no shutdown was run.
- 2026-12-27: Round 24: if the Mac sleeps, locks or switches user before the good morning words are written, the greeting (and the rest note) comes back at the next unlock instead of being lost for the day. A greeting already written, or replaced by good night, does not come back. Morning apps open at the interruption and again, if not running, at the second greeting. Reproduced first, then fixed; simulated events only.
- 2026-12-27: Round 25: with the day set to start at 1, 2 or 3 AM, a first unlock after that hour says "good morning", not "good evening".
- 2026-12-27: Round 26: probed the phrase matcher with about 70 everyday sentences. Now heard: "잘께", "잘꺼야", "자겠습니다", "굿밤", "꿈나라로", "sleeping now", "nighty night", "hit the hay". No longer mistaken for good night: questions ("언제 잘 거야"), requests ("취침 모드 꺼 줘") and talk about sleep. "자자" alone stays unheard, because "자, 자, 시작하자" sounds the same. Text only, not real speech.
- 2026-12-27: Launched the Round 26 notch app build for 48 s with --no-greetings: no crash or console output, 0.01 s CPU over 40 idle s. Stopped afterwards.
- 2026-12-27: Round 27: the bedtime reminder no longer uses up its three showings on a locked Mac; it waits and shows after unlocking. Leaving while it is up does not count as unanswered. Showings left unanswered one night no longer reduce the next night's (reproduced first). Simulated clock and lock state only.
- 2026-12-27: Round 28: if the microphone changes while listening (headset plugged in or removed), listening stops with a message instead of waiting in silence. Tested with a posted notification only; not tried with a real headset.
- 2026-12-27: Round 29: a key still held down from typing the password no longer skips the morning greeting; a new press or a click still does (made-up key events only). Removed the build warnings Round 28 had added.
- 2026-12-27: Round 30: the same partial text delivered again no longer restarts the quiet gap, so good night is not delayed (tested with a fake listener; not seen with real speech).
- 2026-12-27: Round 31: the date on the open notch card stayed at the day the app was started; it is now read each time the card is drawn. The card also suggests "good night" when listening in English, and long speech shows its newest words. Tested with a fake date, not by running overnight.
- 2026-12-27: Round 32: talk about someone else sleeping ("아기가 잘 자", "엄마는 자러 갔어") or sleep as a topic ("sleep timer") no longer starts good night; a few more English phrases do. Text only, not a real voice.
- 2026-12-27: Round 33: "자자" and "night" start good night when they are all that was said, not inside a longer sentence. Text only, not a real voice.
- 2026-12-27: Round 34: "5 more minutes" on the bedtime reminder did nothing in the last minutes of its three-hour window (and an unanswered reminder stayed up in the last ten); it now closes until tomorrow. Tested with fixed dates, not at a real bedtime.
- 2026-12-27: Round 35: speech recognition messages name the language ("한국어") instead of its code ("ko-KR").
- 2026-12-27: Round 36: "not tonight" pressed while the clock was wrongly set ahead no longer silences the bedtime reminder until that date. Tested with fixed dates.
- 2026-12-27: Round 37: "launch at login" can be turned off while macOS still waits for approval (before, the switch did nothing and the request stayed). The approval note also updates when the app becomes active again. Tested with a fake login item; the real Login Items were not touched. Not bundled yet: the owner was running the Round 36 build from `dist/`.
- 2026-12-27: Round 38: good morning redesign: handwriting and 3D background, 20 s hold, name setup (sir / 지후 / other), ani-plan's plan and pet on screen, ani-plan opens with the app, app name in one place. Pictures looked at (sample plan items, real dog sprite); not run live.
- 2026-12-27: Wave glow is one smooth picture per wave instead of 24 strokes that showed as rings; a test fails if the rings come back.
