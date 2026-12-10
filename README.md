# Non-sense

## 프로젝트 소개 (Background & Purpose)

Non-sense는 오감(Sense) 중 시각, 또는 시각과 청각 모두에 어려움이 있는 분들의 보행을 돕기 위해 만든 오픈소스 iOS·watchOS 앱입니다.

흰지팡이는 지면의 단차와 점자블록을 읽는 데 가장 중요한 도구이지만, 상체 높이의 장애물, 소리 없이 다가오는 저고도 배달로봇, 끊기거나 훼손된 점자블록, 횡단보도 신호등의 색 변화까지 모두 감지하기는 어렵습니다. 또한 기존의 많은 보행 보조 앱들은 음성 안내에만 의존하고 있어, 주변 차량 소리를 들어야 하는 시각장애인에게 혼란을 주거나 청력 손실이 함께 있는 시청각장애인은 사실상 사용하기 어렵다는 문제가 있습니다.

이 프로젝트는 학기 중 진행한 팀 프로젝트에서 출발했지만, 비슷한 고민을 하거나 관련 기술을 연구하는 분들과 나누고 함께 발전시킬 수 있도록 오픈소스로 공개합니다.

---

## 리서치 및 설계 근거 (Research & Design Rationale)

### 1. 현장 인터뷰 — 밀알복지재단 헬렌켈러센터
- 보행 중 여러 사물을 동시에 읽어주는 과도한 소리와, 방향이나 상태마다 횟수를 외워야 하는 복잡한 진동 패턴은 실제 거리에서 큰 부담이 됩니다.
- 잔존 청력으로 주변을 파악하는 보행자에게 지속적인 이어폰 출력은 오히려 위험할 수 있습니다.
- 이를 반영해 소리는 어떤 위험 사물인지 구분하는 역할을 전담하되 안전할 때는 침묵을 유지하고, Apple Watch 진동은 복잡한 패턴을 없애 가장 위험한 상황일 때만 ON/OFF로 울리도록 단순화했습니다.

### 2. 시각·저시력자 접근성 논문 참고
- 고시인성·고대비 설계 (Ming et al., 2021; Lindner et al., 1996; 한국디지털콘텐츠학회, 2022): 어두운 배경 위 고대비 컬러(노랑, 흰색, 하늘색)를 사용해 시인성을 확보했습니다.
- 사용성 및 음성 인터페이스 (Hakobyan et al., 2012; Shoaib et al., 2023; Vrysis et al., 2023; Andrew & Tigwell, 2025; Watanabe et al., 2015): 큰 터치 영역과 2단계 최소 UI, OS 스크린리더 오독을 보완한 앱 내장 한국어 TTS를 적용했습니다.

---

## 주요 기능 및 구조 (Key Features & Architecture)

- 온디바이스 CoreML 3종 동시 추론 (오프라인 실시간 처리)
  - yolo11n.mlpackage: 사람, 차량, 자전거, 저고도 장애물(배달로봇 등)을 실시간으로 감지하며, 화면 세로 높이 45% 이상의 근접 객체만 경고해 원거리 오알림을 줄입니다.
  - tactile_paving.mlpackage (blind_navigation v2.2.0): 보도 위 점자블록 인식 및 경로 이탈을 감지합니다.
  - crosswalk_traffic.mlpackage (crosswalk-traffic-light-detection-yolov5): 한국 도로 환경에 맞춘 횡단보도 및 적/녹 보행 신호등을 인식합니다.

- 위험 우선순위 (사물 위계 Top 3) 및 공간음향
  - 1순위 (최고 위험): 적색 신호, 차량, 자전거/오토바이, 저고도 배달로봇, 횡단보도 진입
  - 2순위 (근접 주의): 근접 보행자 (45% 이상)
  - 3순위 (진행 안내): 점자블록 유지, 녹색 신호
  - 화면에는 감지된 모든 객체를 표시하되, 음성·진동 알림은 가장 위험한 상위 3개만 선별합니다.
  - 거리에 비례하는 비프음(1.05s ~ 0.14s)과 좌우 94:6 3D 공간음향 패닝, 내장 한국어 TTS(AVSpeechSynthesizer)를 제공합니다.

- 시청각장애인 청력 개인화 및 워치 연동
  - HealthKit(HKAudiogramSample)으로 AirPods Pro 청력검사(250~8000Hz) 데이터를 불러와 사용자가 잘 들을 수 있는 주파수로 경고음을 맞춰 줍니다.
  - Apple Watch에서는 HKWorkoutSession을 통해 손목을 내린 상태에서도 위험 시 진동 알림을 놓치지 않도록 했습니다.

- 접근성 2단계 최소 UI
  - iPhone 홈: 청력 설정, 좌/우 2분할 모드(시각장애인용 / 시청각장애인용), 1초 길게 눌러 보행 안내 시작
  - iPhone 보행 화면: 상단 1/3 종료 존, 하단 1/3 모드 전환 존 (비장애인 시연·협업용 점선 가이드 포함)
  - Apple Watch: 오터치를 막기 위한 1초 길게 누르기 원형 보행 모드 ON/OFF 버튼

---

## 프로젝트 폴더 구성 (Project Structure)

- GuardianVision/: iOS 메인 앱 소스 (VisionManager, AudioHapticManager, HearingProfileManager, HearingProfileView, ContentView 등)
- GuardianVisionWatch Watch App/: watchOS 앱 소스 (WatchHapticManager, ContentView)
- yolo11n.mlpackage / tactile_paving.mlpackage / crosswalk_traffic.mlpackage: 온디바이스 CoreML 모델 3종

---

## 실행 환경 및 방법 (Requirements & How to Run)

- 개발 환경: Xcode 27.2 / SwiftUI / CoreML / Vision / AVFoundation / HealthKit / WatchConnectivity
- 테스트 기기: iPhone 14 (iOS 26+) & Apple Watch SE (watchOS 26+)

1. 이 저장소를 클론한 뒤 GuardianVision.xcodeproj를 Xcode로 엽니다.
2. GuardianVision 및 GuardianVisionWatch Watch App 두 타겟의 Signing & Capabilities > Team을 본인의 Apple ID로 설정합니다.
3. 카메라와 HealthKit 사용을 위해 실물 iPhone을 연결하고 GuardianVision 스킴으로 빌드 및 실행(⌘ + R)합니다.
4. Apple Watch 연동을 사용할 경우 GuardianVisionWatch Watch App 타겟을 워치에 설치하고, 기기 내 카메라·건강 권한을 허용합니다.

---

## 만든 사람들 (Team JCJ)

- 전민혁 (@WINDOWXPIMO) — 기획, iOS/watchOS 개발, CoreML 온디바이스 파이프라인 및 공간음향·접근성 UX 설계
- 최지혁 (@kyle031837) — 제품·웨어러블 컨셉 및 리서치 협업
- 정용진 (@dragonj5487) — 비주얼·콘텐츠 및 리서치 협업

---

미숙한 저희의 프로젝트를 지켜봐 주셔서 감사합니다.
시각·시청각장애인의 더 안전한 보행을 위해 관련된 지식이나 경험을 가지고 계신 분들의 연락을 기다리고 있겠습니다. 감사합니다.
Contact: ol333x@gmail.com

---
---

# Non-sense (English)

## Background & Purpose

Non-sense is an open-source iOS and watchOS walking-assistance app built for people who have lost vision, or both vision and hearing, among the five senses.

While a white cane is essential for reading ground-level steps and tactile paving, it cannot easily detect upper-body obstacles, silent low-profile delivery robots, broken tactile blocks, or crosswalk traffic signal colors. Most existing mobility apps also rely heavily on voice narration, which can interfere with residual hearing needed to monitor traffic, and makes them largely unusable for deafblind users.

Although this began as a team studio project, we are releasing it as an open-source repository so others interested in accessible mobility can inspect, test, and build upon it.

---

## Research & Design Rationale

### 1. Field Interview — Milal Welfare Foundation Helen Keller Center
- Continuous narration of every nearby object and vibration patterns that require memorization create heavy cognitive load while walking.
- For users who rely on residual hearing to stay aware of their surroundings, constant audio output can be dangerous.
- In response, audio is used solely to identify hazards and stays silent when safe, while Apple Watch haptics are simplified to a binary ON/OFF alert triggered only for top-priority dangers.

### 2. Academic Research on Low-Vision Accessibility
- High-Contrast Visuals (Ming et al., 2021; Lindner et al., 1996; J.DCS, 2022): High-contrast yellow, white, and sky-blue accents over a dark background.
- Usability & Voice Interface (Hakobyan et al., 2012; Shoaib et al., 2023; Vrysis et al., 2023; Andrew & Tigwell, 2025; Watanabe et al., 2015): Large touch targets, a minimal 2-step flow, and built-in Korean TTS (AVSpeechSynthesizer) to avoid OS screen-reader mispronunciations.

---

## Key Features & Architecture

- On-Device CoreML Multi-Model Inference (Offline & Real-time)
  - yolo11n.mlpackage: Detects pedestrians, vehicles, bicycles, and low-profile obstacles (such as delivery robots), filtering out distant pedestrians below 45% of screen height.
  - tactile_paving.mlpackage (blind_navigation v2.2.0): Recognizes tactile paving blocks and detects path deviation.
  - crosswalk_traffic.mlpackage (crosswalk-traffic-light-detection-yolov5): Detects crosswalks and red/green pedestrian signals tailored to Korean roads.

- Hazard Hierarchy (Top 3) & Spatial Audio
  - Priority 1 (Critical): Red traffic light, vehicles, bicycles/motorcycles, low-profile delivery robots, crosswalk entry
  - Priority 2 (Proximity): Close pedestrians (45% or more of frame height)
  - Priority 3 (Guidance): Tactile paving alignment, green traffic light
  - Shows all detected bounding boxes on-screen for testing and demos, while limiting audio/haptic alerts to the top 3 hazards.
  - Provides distance-proportional beeps (1.05s ~ 0.14s), 94:6 left/right 3D spatial audio panning, and built-in Korean TTS.

- Hearing Personalization & Apple Watch Haptics
  - Imports AirPods Pro audiogram data (250–8000Hz) via HealthKit (HKAudiogramSample) to adjust alert frequencies to the user's audible range.
  - Uses HKWorkoutSession so Apple Watch continues delivering haptics even when the wrist is lowered.

- Accessible 2-Step Minimal UI
  - iPhone Home: Hearing setup, split Blind / Deafblind mode cards, and a 1-second long-press start button
  - iPhone Walking View: Top 1/3 exit zone and bottom 1/3 mode-switch zone (with dashed visual guides for sighted demonstrators)
  - Apple Watch: Large circular 1-second long-press button to toggle walking mode ON/OFF

---

## Project Structure

- GuardianVision/: Main iOS app source (VisionManager, AudioHapticManager, HearingProfileManager, HearingProfileView, ContentView, etc.)
- GuardianVisionWatch Watch App/: watchOS app source (WatchHapticManager, ContentView)
- yolo11n.mlpackage / tactile_paving.mlpackage / crosswalk_traffic.mlpackage: Three on-device CoreML models

---

## Requirements & How to Run

- Environment: Xcode 27.2 / SwiftUI / CoreML / Vision / AVFoundation / HealthKit / WatchConnectivity
- Tested Devices: iPhone 14 (iOS 26+) & Apple Watch SE (watchOS 26+)

1. Clone this repository and open GuardianVision.xcodeproj in Xcode.
2. Under Signing & Capabilities > Team, assign your own Apple ID to both GuardianVision and GuardianVisionWatch Watch App targets.
3. Connect a physical iPhone (required for live camera and HealthKit) and build & run (⌘ + R) the GuardianVision scheme.
4. For Apple Watch support, install GuardianVisionWatch Watch App on your paired watch and grant Camera and Health permissions on both devices.

---

## Contributors (Team JCJ)

- Minhyeok Jeon (@WINDOWXPIMO) — Concept, iOS/watchOS development, CoreML pipeline, spatial audio & accessibility UX
- Jihyeok Choi (@kyle031837) — Product/wearable concept & research collaboration
- Yongjin Jung (@dragonj5487) — Visual design & research collaboration

---

Thank you for taking the time to look at our still-growing project.
We welcome contact and insights from anyone with knowledge or experience in making walking safer for blind and deafblind people. Thank you.
Contact: ol333x@gmail.com
