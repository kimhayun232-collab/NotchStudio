# NotchStudio

A small, open-source macOS utility that turns the MacBook notch into a live surface:
volume and brightness indicators, what's playing, and a player you pull down with two
fingers. Written in Swift and SwiftUI, with every motion built on springs.

[![Build](https://github.com/kimhayun232-collab/NotchStudio/actions/workflows/build.yml/badge.svg)](https://github.com/kimhayun232-collab/NotchStudio/actions/workflows/build.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange)
![License: MIT](https://img.shields.io/badge/license-MIT-blue)

> **Status: early preview (v0.1).** The code builds on GitHub's macOS runners, but it is
> brand new and hasn't been through real-world use yet. Expect rough edges, and please
> open an issue when you find one.

[한국어 안내는 아래에 있어요.](#한국어-안내)

---

## Features

**Volume and brightness, in the notch**
- Press a volume or brightness key and the notch widens sideways at once: an icon on the
  left, a level bar and the number on the right.
- It fades away one second after your last press.
- Optional: replace the system's own indicator entirely (needs Accessibility access).
  Hold ⌥⇧ for fine steps, like macOS.

**Now playing**
- While music plays, the album art sits to the left of the notch and a small moving
  waveform to the right.
- Rest the pointer on the notch and it swells slightly.
- Swipe down with two fingers and the notch opens into a player: artwork, title, artist,
  a scrubbable progress bar, previous / play-pause / next, and a volume slider.
- Move the pointer away or click anywhere else and it closes immediately.
- Works with Apple Music and Spotify. Click the artwork to bring the player app forward.

**Motion**
- Everything moves on SwiftUI springs described by **duration** and **bounce**, never
  ease-in-out curves.
- Plain UI changes use bounce 0. Things that react to your hand (hover, button
  presses, the swipe) use a bounce between 0.1 and 0.3.
- While your fingers are on the trackpad, the player follows them. When you let go, a
  spring takes over *from the same position and at the same speed*, so there is no jump
  or pause at the hand-off. See [`SpringDriver.swift`](Sources/NotchStudio/Motion/SpringDriver.swift).

**Also**
- Lives on every Space, including full-screen apps, and never steals focus.
- On screens without a notch, a virtual notch appears only when there's something to show.
- Menu bar item with Settings and Quit. Optional launch at login.

## Requirements

- macOS 14 Sonoma or later
- A MacBook with a notch for the full effect (other Macs get a virtual notch)
- To build: Xcode 15 or later (free from the Mac App Store)

## Getting started

You don't need to know Swift to run it. These steps take about five minutes.

1. **Install Xcode** from the Mac App Store and open it once so it can finish setting up.
2. **Download the code.** On this page click the green **Code** button, then
   **Download ZIP**, and unzip it. (Or, in Terminal:
   `git clone https://github.com/kimhayun232-collab/NotchStudio.git`)
3. **Open the project.** Double-click **`Package.swift`** in the NotchStudio folder.
   Xcode opens it as a project. Wait for the progress bar at the top to finish.
4. **Pick the target.** In the toolbar at the top, make sure the scheme says
   **NotchStudio** and the destination says **My Mac**.
5. **Run.** Press **⌘R** (or the ▶︎ button). Nothing opens as a window: look at your
   notch and the new icon in the menu bar.
6. **Try it.** Press a volume key. Play a song in Music, rest the pointer on the notch,
   and swipe down with two fingers.

To stop the app, press **⌘.** in Xcode, or use **Quit NotchStudio** in its menu bar icon.

### Make a real app you can keep

Running from Xcode stops when you close Xcode. To get a `NotchStudio.app` you can put in
Applications:

```bash
cd path/to/NotchStudio
./scripts/build-app.sh
```

The app lands in `build/NotchStudio.app`. Drag it into Applications. The first time,
right-click it and choose **Open**, because it isn't signed with an Apple Developer ID.

Every push to `main` also builds the app on GitHub Actions. Open the latest run in the
**Actions** tab and download **NotchStudio-app** at the bottom of the page.

## Permissions

| Permission | Asked when | Why |
| --- | --- | --- |
| **Accessibility** | You turn on *Replace the system indicator* | To catch the volume and brightness keys before macOS draws its own indicator |
| **Automation** (Music, Spotify) | The first time music plays | To read the artwork and position, and to send play, pause and skip |

Without Accessibility access, the volume indicator still works (alongside the system's),
and brightness is detected by watching the display level.

If you run from Xcode, macOS attributes these permissions to Xcode. That's expected.

## How it works

```
Sources/NotchStudio
├── App/            entry point, app delegate, NotchCoordinator (wires everything)
├── Notch/          panel window, geometry, notch shape, view model, root view
├── Views/          indicator, compact now-playing, open player, controls, settings
├── Motion/         spring presets and SpringDriver (gesture → spring hand-off)
├── Services/       volume (Core Audio), brightness, media key tap
├── NowPlaying/     sources for MediaRemote, Music and Spotify
└── Support/        preferences, permissions, small helpers
Tests/NotchStudioTests  unit tests (swift test)
```

- **The window** is a borderless, transparent `NSPanel` above the menu bar. It ignores
  the mouse until the pointer is on the notch, so it never blocks clicks.
- **Notch size** comes from `NSScreen.safeAreaInsets` and the auxiliary top areas on
  either side of the camera housing.
- **Volume** uses Core Audio's public properties and listeners, so changes from anywhere
  (keys, Control Center, AirPods) show up.
- **Swipes** are read from trackpad scroll phases. `ScrollTracker` estimates velocity
  from the last ~80 ms, and `SpringDriver` evaluates `Spring.value(target:initialVelocity:time:)`
  every display frame.

### Tests

`swift test` runs unit tests for the parts that don't need a real notch: the spring
presets and the velocity hand-off, rubber banding, swipe velocity, volume and brightness
steps, playback time, and the notch shape. GitHub Actions runs them on every push.
What they can't cover is how it feels on a real MacBook, so reports from real use are
the most useful contribution right now.

### Private APIs and their limits

macOS has no public API for some of this, so NotchStudio uses the same techniques other
notch utilities rely on, loaded at runtime so that nothing crashes if they disappear:

- **Brightness** reads and writes through the private `DisplayServices` framework.
- **Now playing from any app** (browsers, video) uses the private `MediaRemote`
  framework. Since macOS 15.4, Apple only answers it for its own apps, so on current
  systems NotchStudio falls back to the public AppleScript interfaces of **Music** and
  **Spotify**. Other players aren't shown there yet.
- **The waveform is decorative.** It animates while music plays, but it isn't driven by
  the real audio. Analysing system audio would need screen-recording permission.

Because of the private frameworks and the event tap, NotchStudio can't be distributed
through the Mac App Store.

## Roadmap

- [ ] Real audio-reactive waveform (ScreenCaptureKit audio, opt-in)
- [ ] More players through the MediaRemote workaround on macOS 15.4+
- [ ] Battery and charging indicator
- [ ] File shelf: drop files on the notch to keep them for later
- [ ] Per-display settings for multiple monitors
- [ ] Localization (Korean first)

## Contributing

Issues and pull requests are welcome. If you change motion, keep to the rule above:
springs with duration and bounce, bounce 0 for plain UI, 0.1–0.3 for direct interaction.
Presets live in [`Motion.swift`](Sources/NotchStudio/Motion/Motion.swift).

## Acknowledgements

- Inspired by notch apps such as Alcove and Droppy. NotchStudio shares no code with them.
- Spring parameters follow Apple's duration and bounce model from WWDC23, "Animate with springs".
- Developed with help from Claude Code (Anthropic) as a coding assistant.

## License

[MIT](LICENSE). Use it, change it, ship it.

---

## 한국어 안내

NotchStudio는 맥북 노치를 살아 있는 화면으로 바꾸는 오픈소스 macOS 앱이에요.
Swift와 SwiftUI로 만들었고, 모든 움직임은 스프링 애니메이션이에요.

**지금 상태:** 막 공개한 초기 버전(v0.1)이에요. GitHub의 맥 빌드 서버에서 빌드되는 것까지
확인했고, 실제 사용 경험은 아직 쌓이는 중이에요.

**기능**
- **소리·밝기 표시:** 키를 누르는 즉시 노치가 좌우로 펼쳐져 왼쪽에 아이콘, 오른쪽에 막대와
  숫자를 보여 주고 1초 뒤 자연스럽게 사라져요. 원하면 시스템 기본 표시를 대신할 수 있어요.
- **재생 현황:** 음악이 나오면 노치 왼쪽에 앨범 표지, 오른쪽에 움직이는 파형이 떠요.
  마우스를 올리면 살짝 부풀고, 두 손가락으로 쓸어내리면 플레이어가 열려요.
  마우스를 치우거나 다른 곳을 누르면 바로 닫혀요. 애플뮤직과 Spotify를 지원해요.
- **스프링 모션:** Duration과 Bounce로 정의한 스프링만 써요. 일반 UI는 Bounce 0,
  손에 반응하는 요소는 0.1~0.3이에요. 손가락을 뗀 순간의 속도를 그대로 이어받아 움직여요.

**실행 방법**
1. Mac App Store에서 Xcode를 설치하고 한 번 열어 두세요.
2. 이 페이지의 초록색 **Code** 버튼 › **Download ZIP**으로 받아 압축을 푸세요.
3. 폴더 안의 **Package.swift**를 더블클릭하면 Xcode에서 열려요.
4. 위쪽 도구 막대에서 **NotchStudio**와 **My Mac**이 선택돼 있는지 보고 **⌘R**을 누르세요.
5. 창은 뜨지 않아요. 노치와 메뉴 막대의 새 아이콘을 보세요.

계속 쓰려면 터미널에서 `./scripts/build-app.sh`를 실행해 `build/NotchStudio.app`을
응용 프로그램 폴더로 옮기세요. 처음 열 때는 오른쪽 클릭 › **열기**를 누르세요.

**권한:** 시스템 표시를 대신하려면 손쉬운 사용 권한이, 앨범 표지와 재생 제어에는
Music·Spotify 자동화 권한이 필요해요.

라이선스는 MIT예요.
