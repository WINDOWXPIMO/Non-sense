# Non-sense

> **기술이 감각의 빈자리를 메우고, 일상의 두려움을 덜어주는 오픈소스 보행 보조 프로젝트**  
> *An open-source iOS & watchOS walking-assistance project built to fill the sensory gaps of everyday mobility.*

---

## 왜 Non-sense인가요? (Background & Purpose)

흰지팡이(White Cane)는 시각장애인이 지면의 단차와 점자블록을 읽는 가장 신뢰할 수 있는 도구입니다. 하지만 흰지팡이만으로는 **상체 높이의 장애물, 소리 없이 낮게 접근하는 배달로봇, 끊기거나 훼손된 점자블록, 그리고 횡단보도 신호등의 색 변화**까지 모두 감지하기 어렵습니다.

또한 시중에 나와 있는 많은 보행 보조 앱들은 대부분 **음성 안내**에만 의존합니다. 이는 잔존 청력으로 주변 차량과 환경 소리를 파악해야 하는 시각장애인에게 오히려 소음과 혼란을 주거나, 청력 손실이 동반된 **시청각장애인(이중감각장애)**에게는 사실상 사용할 수 없는 장벽이 되곤 합니다.

**Non-sense**는 *"기존 감각을 방해하지 않으면서, 꼭 필요한 순간에만 가장 직관적인 신호를 전하자"*는 고민에서 출발했습니다. 이 프로젝트는 단순한 학기 과제를 넘어, 시각·시청각장애인의 더 안전하고 독립적인 보행을 위해 누구나 열람하고 개선에 참여할 수 있는 오픈소스로 공개합니다.

---

## 리서치 및 설계 근거 (Research & Design Rationale)

### 1. 현장 인터뷰 인사이트 — 밀알복지재단 헬렌켈러센터
- **인지 부하 문제**: 보행 중 여러 사물을 동시에 읽어주는 과도한 소리와, 방향·상태마다 횟수를 외워야 하는 복잡한 진동 패턴은 실제 거리에서 큰 부담이 됩니다.
- **잔존 청력 보호**: 주변 소리로 위험을 판단하는 보행자에게 지속적인 이어폰 출력은 오히려 위험 요소가 될 수 있습니다.
- **설계 반영**: 소리는 어떤 위험 사물인지 구분하는 역할을 전담하되 **안전할 때는 침묵**을 유지하고, Apple Watch 진동은 복잡한 패턴을 없애 **위계상 최고 위험일 때만 ON/OFF**로 단순화했습니다.

### 2. 시각·저시력자 접근성 논문 근거
- **고시인성·고대비 설계** *(Ming et al., 2021; Lindner et al., 1996; 한국디지털콘텐츠학회, 2022)*: 어두운 배경 위 고대비 전경(옐로우·화이트·스카이블루)을 기반으로 시인성을 확보했습니다.
- **당사자 실증 사용성** *(Hakobyan et al., 2012; Shoaib et al., 2023; Vrysis et al., 2023; Andrew & Tigwell, 2025; Watanabe et al., 2015)*: 큰 터치 영역과 2단계 최소 구조, OS 스크린리더 오독을 보완한 앱 내장 한국어 TTS를 적용했습니다.

---

## 핵심 기능 및 기술 아키텍처 (Key Features & Architecture)

- **온디바이스 CoreML 3종 동시 추론 (Offline & Real-time)**
  - `yolo11n.mlpackage`: 사람·차량·자전거·저고도 장애물(배달로봇 등)을 실시간 감지하며, 화면 세로 높이 45% 이상의 근접 객체만 경고해 원거리 오알림을 차단합니다.
  - `tactile_paving.mlpackage` (`blind_navigation v2.2.0`): 보도 위 점자블록 인식 및 경로 이탈을 감지합니다.
  - `crosswalk_traffic.mlpackage` (`crosswalk-traffic-light-detection-yolov5`): 한국 도로 환경에 맞춘 횡단보도 및 적/녹 보행 신호등을 인식합니다.
- **위험 우선순위(사물 위계 Top 3) 및 공간음향**
  - **1순위(최고 위험)**: 적색 신호 · 차량 · 자전거/오토바이 · 저고도 배달로봇 · 횡단보도 진입
  - **2순위(근접 주의)**: 근접 보행자(45% 이상)
  - **3순위(진행 안내)**: 점자블록 유지 · 녹색 신호
  - 화면에는 감지된 모든 객체를 표시하되, 음성·진동 알림은 가장 위험한 상위 3개만 선별합니다.
  - 거리에 비례하는 후방센서식 비프음(`1.05s ~ 0.14s`)과 좌우 `94:6` 3D 공간음향 패닝, 내장 한국어 TTS(`AVSpeechSynthesizer`)를 제공합니다.
- **시청각장애인 맞춤 청력 개인화 & 백그라운드 워치 진동**
  - `HealthKit (HKAudiogramSample)`을 통해 AirPods Pro 청력검사(250~8000Hz) 데이터를 불러와 사용자가 가장 잘 들을 수 있는 주파수로 경고음을 맞춤 생성합니다.
  - `HKWorkoutSession`을 활용해 손목을 내려 워치 화면이 꺼져 있어도 백그라운드에서 진동 알림을 놓치지 않습니다.
- **접근성 2단계 최소 UI**
  - **iPhone 홈**: 청력 설정 · 좌/우 2분할 모드(시각장애인용 / 시청각장애인용) · 1초 길게 눌러 보행 안내 시작
  - **iPhone 보행 화면**: 상단 1/3 종료 존 · 하단 1/3 모드 전환 존 (비장애인 시연·협업을 위한 점선 가이드 포함)
  - **Apple Watch**: 오터치를 방지하는 1초 길게 누르기 원형 보행 모드 ON/OFF 버튼

---

## 프로젝트 구조 (Project Structure)

- `GuardianVision/`: iOS 메인 앱 소스 (`VisionManager`, `AudioHapticManager`, `HearingProfileManager`, `HearingProfileView`, `ContentView` 등)
- `GuardianVisionWatch Watch App/`: watchOS 앱 소스 (`WatchHapticManager`, `ContentView`)
- `yolo11n.mlpackage` / `tactile_paving.mlpackage` / `crosswalk_traffic.mlpackage`: 온디바이스 CoreML 모델 3종

---

## 실행 환경 및 적용 방법 (Requirements & How to Run)

- **개발 환경**: Xcode 27.2 / SwiftUI / CoreML / Vision / AVFoundation / HealthKit / WatchConnectivity
- **테스트 기기**: iPhone 14 (iOS 26+) & Apple Watch SE (watchOS 26+)

1. 이 저장소를 클론한 뒤 `GuardianVision.xcodeproj`를 Xcode로 엽니다.
2. `GuardianVision` 및 `GuardianVisionWatch Watch App` 두 타겟의 **Signing & Capabilities > Team**을 본인의 Apple ID로 설정합니다.
3. 카메라와 HealthKit 사용을 위해 시뮬레이터가 아닌 **실물 iPhone**을 연결하고 `GuardianVision` 스킴으로 빌드·실행(`⌘ + R`)합니다.
4. Apple Watch 연동을 사용할 경우 `GuardianVisionWatch Watch App` 타겟을 워치에 설치하고, 기기 내 카메라·건강 권한을 허용합니다.

---

## 함께 만든 사람들 (Team JCJ)

- **전민혁** ([@WINDOWXPIMO](https://github.com/WINDOWXPIMO)) — 기획, iOS/watchOS 개발, CoreML 온디바이스 파이프라인 및 공간음향·접근성 UX 설계
- **최지혁** ([@kyle031837](https://github.com/kyle031837)) — 제품·웨어러블 컨셉 및 리서치 협업
- **정용진** ([@dragonj5487](https://github.com/dragonj5487)) — 비주얼·콘텐츠 및 리서치 협업

---

> **미숙한 저희의 프로젝트를 지켜봐 주셔서 감사합니다.**  
> **시각·시청각장애인의 더 안전한 보행을 위해, 관련된 지식이나 경험을 가지고 계신 분들의 조언과 연락을 언제든 기다리고 있겠습니다. 감사합니다.**  
> 📩 Contact: **ol333x@gmail.com**

---
---

# Non-sense (English Documentation)

## Why Non-sense? (Background & Purpose)

A white cane is an essential tool for reading ground-level steps and tactile paving, yet it cannot detect **upper-body obstacles, silent low-profile delivery robots, broken or missing tactile blocks, or crosswalk traffic signal colors** on its own.

Furthermore, most existing mobility-aid apps rely heavily on continuous voice narration. For blind users who depend on residual hearing to monitor nearby traffic, excessive audio creates dangerous interference—and for **deafblind users**, voice-only apps are largely unusable.

**Non-sense** began with a simple goal: *"Deliver only the most intuitive signals at the exact moment they are needed, without obstructing existing senses."* Beyond a university studio project, we are releasing this as an open-source foundation so anyone can inspect, test, and improve accessible mobility technology.

---

## Research & Design Rationale

### 1. Field Interview — Milal Welfare Foundation Helen Keller Center
- **Cognitive Load**: Continuous narration of every nearby object and multi-pattern vibrations that require memorization create heavy cognitive load while walking.
- **Protecting Residual Hearing**: Audio output must not drown out real-world traffic cues.
- **Design Decision**: Audio is dedicated to identifying hazards and stays **silent when the path is safe**, while Apple Watch haptics are simplified to a **binary ON/OFF alert** triggered only for top-priority dangers.

### 2. Academic Research on Low-Vision Color & Accessibility
- **High-Contrast Visuals** *(Ming et al., 2021; Lindner et al., 1996; J.DCS, 2022)*: High-contrast yellow, white, and sky-blue accents over a deep dark background.
- **Usability & Voice Interface** *(Hakobyan et al., 2012; Shoaib et al., 2023; Vrysis et al., 2023; Andrew & Tigwell, 2025; Watanabe et al., 2015)*: Oversized touch zones, a minimal 2-step flow, and built-in Korean TTS (`AVSpeechSynthesizer`) to prevent OS screen-reader mispronunciations.

---

## Key Features & Technical Architecture

- **On-Device CoreML Multi-Model Inference (Offline & Real-time)**
  - `yolo11n.mlpackage`: Detects pedestrians, vehicles, bicycles, and low-profile obstacles (e.g., delivery robots), filtering out distant pedestrians below 45% of screen height.
  - `tactile_paving.mlpackage` (`blind_navigation v2.2.0`): Recognizes tactile paving blocks and detects path deviation.
  - `crosswalk_traffic.mlpackage` (`crosswalk-traffic-light-detection-yolov5`): Detects crosswalks and red/green pedestrian signals tailored to Korean roads.
- **Hazard Hierarchy (Top 3) & Spatial Audio**
  - **Priority 1 (Critical)**: Red traffic light, vehicles, bicycles/motorcycles, low-profile delivery robots, crosswalk entry.
  - **Priority 2 (Proximity)**: Close pedestrians (≥45% frame height).
  - **Priority 3 (Guidance)**: Tactile paving alignment, green traffic light.
  - Displays all detected bounding boxes on-screen for demos/monitoring, while restricting audio/haptic alerts to the top 3 hazards.
  - Distance-proportional beeps (`1.05s ~ 0.14s`), `94:6` left/right 3D spatial audio panning, and built-in Korean TTS.
- **Deafblind Hearing Personalization & Background Watch Haptics**
  - Imports AirPods Pro audiogram data (`250–8000Hz`) via `HealthKit (HKAudiogramSample)` to tailor alert frequencies to the user's audible spectrum.
  - Uses `HKWorkoutSession` so Apple Watch continues delivering haptics even when the wrist is lowered.
- **Accessible 2-Step Minimal UI**
  - **iPhone Home**: Hearing setup, split Blind / Deafblind mode cards, and a 1-second long-press start button.
  - **iPhone Walking View**: Top 1/3 exit zone and bottom 1/3 mode-switch zone (with subtle dashed visual guides for sighted demonstrators).
  - **Apple Watch**: Large circular 1-second long-press button to toggle walking mode ON/OFF.

---

## Project Structure

- `GuardianVision/`: Main iOS app source (`VisionManager`, `AudioHapticManager`, `HearingProfileManager`, `HearingProfileView`, `ContentView`, etc.)
- `GuardianVisionWatch Watch App/`: watchOS app source (`WatchHapticManager`, `ContentView`)
- `yolo11n.mlpackage` / `tactile_paving.mlpackage` / `crosswalk_traffic.mlpackage`: Three on-device CoreML models

---

## Requirements & How to Run

- **Environment**: Xcode 27.2 / SwiftUI / CoreML / Vision / AVFoundation / HealthKit / WatchConnectivity
- **Tested Devices**: iPhone 14 (iOS 26+) & Apple Watch SE (watchOS 26+)

1. Clone this repository and open `GuardianVision.xcodeproj` in Xcode.
2. Under **Signing & Capabilities > Team**, assign your own Apple ID to both `GuardianVision` and `GuardianVisionWatch Watch App` targets.
3. Connect a physical iPhone (required for live camera and HealthKit) and build & run (`⌘ + R`) the `GuardianVision` scheme.
4. For Apple Watch support, install `GuardianVisionWatch Watch App` on your paired watch and grant Camera and Health permissions on both devices.

---

## Contributors (Team JCJ)

- **Minhyeok Jeon** ([@WINDOWXPIMO](https://github.com/WINDOWXPIMO)) — Concept, iOS/watchOS development, CoreML pipeline, spatial audio & accessibility UX
- **Jihyeok Choi** ([@kyle031837](https://github.com/kyle031837)) — Product/wearable concept & research collaboration
- **Yongjin Jung** ([@dragonj5487](https://github.com/dragonj5487)) — Visual design & research collaboration

---

> **Thank you for taking the time to look at our still-growing project.**  
> **We warmly welcome advice, insights, and contact from anyone with knowledge or experience in making mobility safer for blind and deafblind people. Thank you.**  
> 📩 Contact: **ol333x@gmail.com**
