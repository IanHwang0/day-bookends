# Day Bookends (노치 앱 모듈)

하루의 시작과 끝을 맥에서 예쁘게 열고 닫는 모듈이에요.

- **아침:** 하루 첫 잠금 해제 때 차임이 울리고, 부드럽게 움직이는 배경 위에 "good morning"이 한 획씩 써지고, 정해 둔 앱이 열린 뒤 원래 바탕화면으로 녹아들어요.
- **밤:** 노치의 달 버튼을 누르고 "잘게" 또는 "I'm going to sleep"이라고 말하면 "good night"이 써지고, 몇 초 동안 취소할 수 있게 기다린 뒤 잠자기·화면 끄기·종료 중 고른 동작을 해요.

> **상태: 아직 한 번도 빌드하지 않았어요.** 이 코드는 Swift 도구가 없는 클라우드에서 썼어요. 맥에서 아래 "맥에서 확인할 것"을 차례로 해 주세요.

## 폴더 구성

| 경로 | 내용 |
| --- | --- |
| `Sources/DayBookendsCore/` | Foundation만 쓰는 순수 로직. 하루 첫 잠금 해제 규칙, 잘 거라는 말 알아듣기, SVG 경로 읽기, 앱 실행 순서, 밤 동작 명령 |
| `Sources/DayBookends/` | 맥 화면 쪽. 전체 화면 창, 손글씨 애니메이션, 배경, 차임, 음성 인식, 잠자기·종료, 노치용 `MoonButton`, 설정 화면 |
| `Sources/DayBookends/Resources/` | `GoodMorning.svg`, `GoodNight.svg`(자리 표시용), `Chime.wav`(이 프로젝트용으로 직접 합성한 소리) |
| `Sources/DayBookendsDemo/` | 노치 앱 없이 시험하는 메뉴 막대 앱 |
| `Tests/DayBookendsCoreTests/` | 하루 첫 잠금 해제 규칙, 키워드 판별, SVG 파서, 앱 실행 순서 테스트 |
| `HostApp/` | 노치 앱 Info.plist에 넣을 키와 entitlements 예시 |

## 빌드하기

필요한 것: macOS 14 이상, **Xcode 16 이상**(macOS 15 SDK가 있어야 `MeshGradient`가 컴파일돼요).

```bash
cd DayBookends
swift build
swift test
swift run DayBookendsDemo
```

`swift run`으로 띄운 데모는 메뉴 막대의 해 아이콘에서 아침 인사·잘 자 화면을 **미리 볼 수** 있어요. 마이크와 음성 인식은 Info.plist가 있는 진짜 .app에서만 돼서, 데모에서 "듣기"를 누르면 설명 문구만 나와요.

## 노치 앱에 넣기

1. Xcode에서 노치 앱 프로젝트를 열고 **File > Add Package Dependencies… > Add Local…**로 이 `DayBookends` 폴더를 고르고, 앱 타깃에 `DayBookends` 라이브러리를 추가해요.
2. `HostApp/Info-additions.plist`의 키를 앱 Info.plist에 넣어요.
3. Signing & Capabilities에서 App Sandbox를 끄고 Hardened Runtime을 켠 뒤, `HostApp/NotchApp.entitlements`의 두 항목(오디오 입력, Apple Events)을 넣어요.
4. 앱이 켜질 때 한 번 시작해요.

```swift
import DayBookends

// AppDelegate.applicationDidFinishLaunching 또는 @main App의 init() 안에서
DayBookendsController.shared.start()
```

5. 노치 펼침 화면(DynamicNotchKit의 content 뷰)에 달 버튼을 넣어요.

```swift
MoonButton(controller: .shared)
```

6. 설정 창에 `DayBookendsSettingsView(controller: .shared)`를 넣어요. 로그인할 때 켜기 스위치도 여기 있어요.

## 내 손글씨로 바꾸기

지금은 SVG가 자리 표시용이라 맥에 있는 필기체 글꼴로 글자 외곽선을 그린 뒤 채워요. 팔기 전에는 꼭 직접 쓴 글씨로 바꿔 주세요. 그게 이 앱만의 얼굴이 돼요.

1. 아이패드(Procreate)나 Figma 펜으로 "good morning", "good night"을 **채우기 없는 선**으로 써요. 단어마다 한 획이면 가장 예뻐요.
2. SVG로 내보내요. `<path d="…"/>`만 있고 호(A 명령)는 없게 해요.
3. `Resources/GoodMorning.svg`, `GoodNight.svg`에 경로를 붙이고 `data-placeholder="true"`를 지워요.
4. 선 두께는 `Lettering.swift`의 `lineWidth: 5`에서 바꿔요.

차임을 바꾸려면 같은 이름(`Chime.wav`)으로 내 소리를 넣으면 돼요. Apple 시동음이나 Apple의 hello 글씨는 쓰지 않아요.

## 동작 규칙

- **"하루"의 기준:** 기본 오전 4시. 새벽 1시에 잠금을 풀면 전날로 쳐서 다음 날 인사를 미리 써 버리지 않아요.
- **오후·저녁 첫 잠금 해제:** 시간에 맞게 "good afternoon", "good evening"(설정에서 끌 수 있어요).
- **건너뛰기:** 아침 화면은 아무 키나 클릭으로 바로 넘어가고, 그래도 앱은 열려요. 7초가 지나면 무조건 닫혀요.
- **잘 자 판별:** "sleep", "good night", "잘게", "잘 자", "자러" 등. "I'm not going to sleep", "안 잘 거야", "wait", "never mind", "취소" 같은 말이 섞이면 무시해요. 말이 0.7초 멈춘 뒤의 최종 문장으로 판단해서 "sleep… no, not yet"에 잠들지 않아요. 설정에서 내 말을 추가할 수 있어요.
- **밤에 잠깐 깨우기:** 잘 자 후 3시간 안에 맥을 다시 열면 인사하지 않고, 그날 진짜 아침에 인사해요.
- **덮개 닫힘·사용자 전환:** 잠들기 직전이나 다른 사용자로 바뀔 때 듣기, 카운트다운, 인사 화면을 모두 바로 닫아요. 카운트다운이 덮개를 연 뒤 이어서 맥을 다시 재우는 일은 없어요.
- **여러 모니터:** 화면마다 창을 띄우고, 도중에 모니터가 바뀌면 창을 다시 만들어요.
- **포커스:** 인사 화면이 닫히면 원래 쓰던 앱으로 키보드 입력을 돌려줘요.
- **개인정보:** 달 버튼을 누른 동안(최대 8초)만 마이크를 켜고, 기기 안 인식만 써요. 그 언어를 기기 안에서 못 알아들으면 서버로 보내지 않고 멈춰요.
- **동작 감소:** 시스템 설정에서 "동작 줄이기"를 켜면 애니메이션이 짧아지고 배경이 멈춰요.

## 맥에서 확인할 것 (Claude Code 세션용 체크리스트)

1. `swift build`가 경고 없이 되는지. 에러가 나면 고치고, 고친 내용을 이 README 아래 "변경 기록"에 적기.
2. `./scripts/test.sh`가 모두 통과하는지(테스트 83개, Xcode 없이 Command Line Tools만 있어도 돼요).
3. `swift run DayBookendsDemo`에서 "아침 인사 미리 보기": 모든 모니터에 뜨는지, 글씨가 써지는지, 차임이 나는지, 키를 누르면 넘어가는지, 끝나면 창이 완전히 사라지는지.
4. "잘 자 화면 미리 보기": 카운트다운, 취소 버튼, Esc가 되는지, 미리 보기에선 잠들지 않는지.
5. 진짜 흐름: 설정에서 "오늘 인사 기록 지우기" → 맥 잠금(⌃⌘Q) → 잠금 해제 때 인사가 뜨는지. 다시 잠그고 풀면 안 뜨는지.
6. 노치 앱에 넣은 뒤: 달 버튼 → 한국어와 영어로 각각 말해 보기. 이 맥에서 `ko-KR` 기기 내 인식이 되는지 확인하기(안 되면 화면에 이유가 나와요).
7. 잠자기(`pmset sleepnow`), 화면 끄기, 종료(처음에 자동화 허용 창이 뜨는지)를 각각 한 번씩.
8. 활동 상태 보기에서 인사 후 CPU가 0%로 돌아오는지(창이 닫히면 배경 애니메이션도 멈춰야 해요).
9. macOS 14 기기가 있으면 MeshGradient 대신 선형 그라데이션으로 바뀌는지.
10. 인사 화면이 닫힌 뒤 원래 쓰던 앱으로 키보드 입력이 바로 돌아가는지.
11. 인사 도중 외장 모니터를 꽂거나 빼도 모든 화면이 덮이고, 빈 창이 남지 않는지.
12. 잘 자 카운트다운 중에 덮개를 닫았다가 열면 아무것도 하지 않고 취소되는지.
13. 빠른 사용자 전환으로 다른 계정이 화면을 쓰는 동안 인사가 뜨지 않는지.
14. 마이크가 없는 상태(맥 미니 등)나 권한을 거절한 상태에서 달 버튼이 이유를 보여 주는지, 설정의 "권한 열기" 버튼이 맞는 화면을 여는지.

## 배포

`pmset`과 종료 명령은 앱 샌드박스 안에서 막혀서, 맥 앱스토어 대신 **Developer ID 서명 + 공증**으로 직접 파는 방식을 전제로 했어요(NotchNook, Sensei 같은 앱도 직접 팔아요). 앱스토어에 내려면 잠자기·종료를 빼거나 다른 방법을 찾아야 해요.

## 알려진 한계

- 잠금 화면(로그인 창) 위에는 그릴 수 없어서, 인사는 잠금을 푼 직후에 나와요.
- `com.apple.screenIsUnlocked` 알림은 Apple이 공식 문서로 약속한 건 아니라서, 깨어남 + 잠금 상태 확인을 함께 써요.
- 음성 인식은 지금 `SFSpeechRecognizer`예요. macOS 26의 `SpeechAnalyzer`로 옮기려면 `NightListener.begin(localeID:)`만 바꾸면 돼요.
- 빌드와 자동 테스트는 통과했지만, 위 체크리스트 3~14번(실제 화면, 음성, 잠자기·종료)은 아직 직접 확인하지 않았어요.

## 변경 기록

- 2026-12-27: 첫 완성본(빌드 전).
- 2026-12-27 (2차, 빌드 전): 스스로 코드 리뷰 후 고침. 덮개를 닫은 채 카운트다운이 재개되면 맥을 다시 재우던 문제, 인사 후 키보드 포커스가 사라지던 문제, 모니터 연결 변경, 빠른 사용자 전환, Power Nap 깨어남, 마이크 없는 맥에서의 충돌 가능성, 말이 바뀌는 문장, 밤중 깨우기 때의 인사를 고쳤어요. 순수 로직으로 옮긴 판단(SessionSnapshot, NightActionGuard, TranscriptSettler)에 테스트 17개를 더했어요(총 53개).
- 2026-12-27 (3차, 첫 빌드): Xcode 없이 돌도록 테스트를 Swift Testing으로 옮기고, 리뷰에서 찾은 문제를 고쳤어요(현재 총 83개).
  - 아침 화면이 사라지는 0.8초 안에 달 버튼을 누르면 취소 버튼 없이 카운트다운만 돌고 맥이 잠들던 문제.
  - 잘 자 화면이 사라지는 동안 취소하거나 덮개를 닫아도 잠자기가 실행되던 문제.
  - 설정의 "듣기 시험"이 실제로 맥을 재우던 문제.
  - "I'm not going to bed", "자기 싫어", "양파를 잘게 썰어" 같은 말을 잘 거라는 말로 알아듣던 문제.
  - SVG 안내 주석 속 예시 경로까지 읽던 문제, 서머타임 날의 날짜 계산, 심볼릭 링크로 등록한 앱, 실패한 `pmset`을 성공으로 치던 문제.
- 2026-12-27 (4차): 다른 맥에서 앱을 열면 첫 인사 때 바로 꺼지던 문제(리소스 위치)를 고치고, 시험용 앱을 만드는 `./scripts/bundle.sh`를 추가했어요. 취소 시간이 2~3초일 때 글씨가 다 써지기 전에 화면이 닫히던 문제와 설정 문구("오전 12시"), 로그인 자동 실행 오류 안내도 고쳤어요. 화면은 `DAYBOOKENDS_SNAPSHOTS=<폴더> ./scripts/test.sh`로 창을 띄우지 않고 PNG로 확인할 수 있어요.
