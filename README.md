# Day Bookends

맥을 열면 아침 인사를, 잘 때는 밤 인사를 해 주는 노치 앱이에요.

*A Mac notch app that writes "good morning" on your first unlock of the day and puts your Mac to sleep when you say good night. The interface is in Korean.*

**[최신 버전 내려받기](https://github.com/IanHwang0/day-bookends/releases/latest)** · macOS 14 이상 · 베타

<p align="center"><img src="https://github.com/IanHwang0/day-bookends/releases/latest/download/morning.png" width="640" alt="good morning이 손글씨로 써진 아침 화면과 오늘 할 일 목록"></p>

## 하는 일

- **아침:** 하루 첫 잠금 해제 때 차임이 울리고 "good morning"이 손글씨처럼 써져요. 정해 둔 앱도 열어 줘요.
- **밤:** 노치의 달 버튼을 누르고 "잘게"라고 말하면 "good night"이 써지고, 몇 초 뒤 맥이 잠들어요. 그사이에 취소할 수 있어요.
- **잘 시간 알림:** 시간을 정해 두면 노치에서 알려 줘요. 처음에는 꺼져 있어요.
- **ani-plan 연결:** [ani-plan](https://github.com/IanHwang0/ani-plan)을 쓰고 있으면 오늘 할 일과 동물이 아침 화면에 함께 나와요. 없어도 잘 돌아가요.

## 설치

1. [릴리스](https://github.com/IanHwang0/day-bookends/releases/latest)에서 `DayBookends.zip`을 받아 압축을 풀어요.
2. `Day Bookends.app`을 응용 프로그램 폴더로 옮기고 한 번 열어요.
3. 아직 Apple 공증을 받지 않아서 macOS가 처음에 막아요. 시스템 설정 > 개인정보 보호 및 보안에서 아래로 내려가 **그래도 열기**를 눌러요.
4. 부를 이름을 정해요. 독에는 아이콘이 없고, 노치(노치가 없는 맥은 화면 위 가운데)에 마우스를 올리면 나와요.

기다리지 않고 아침 화면을 보려면 설정에서 **지금 미리 보기**를 눌러요. 앱을 한 번 더 열면 설정 창이 떠요. 끄려면 노치를 오른쪽 클릭하고 **Day Bookends 끝내기**를 골라요.

## 알아 두기

- **베타예요.** 음성 인식과 잠자기는 실제 맥에서 아직 충분히 확인하지 못했어요. 저장하지 않은 작업이 있을 때는 잘 자 기능을 쓰지 마세요.
- **개인정보:** 앱은 인터넷에 연결하지 않아요. 달 버튼을 누른 동안(최대 8초)만 마이크를 켜고, 말은 맥 안에서만 알아들어요.
- **문제가 생기면** [이슈](https://github.com/IanHwang0/day-bookends/issues)에 맥 기종, macOS 버전, 있었던 일을 적어 주세요.

## 직접 빌드하기

Xcode 16 이상(또는 같은 버전의 Command Line Tools)이 필요해요.

```sh
bash scripts/check.sh          # 테스트
NotchApp/scripts/bundle.sh     # NotchApp/dist/Day Bookends.app
```

코드 구조와 동작 규칙은 [DayBookends/README.md](DayBookends/README.md)에 있어요.

## 라이선스

앱은 무료로 받아 써도 돼요. 코드는 볼 수 있게 공개했지만 오픈소스 라이선스는 아직 정하지 않아서, 모든 권리는 만든 사람에게 있어요.
