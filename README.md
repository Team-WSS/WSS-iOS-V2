# WSS-iOS-V2

<div align="center">
<img src="https://github.com/user-attachments/assets/6a77d2c5-2f10-4889-a2e8-5a8838c3bf71">
<br/><br/>

웹소설을 기록하고, 추천받고, 이야기 나누는 앱 **웹소소**의 iOS 저장소입니다.<br/>
**1.10.0 버전부터 App Store에 배포**하고 있습니다.

<a href="https://apps.apple.com/kr/app/%EC%9B%B9%EC%86%8C%EC%86%8C-%EC%9B%B9%EC%86%8C%EC%84%A4%EB%8F%84-%EC%86%8C%EC%84%A4%EC%9D%B4%EB%8B%A4/id6738299124">
    <img src="https://github.com/user-attachments/assets/ff532d33-22b8-40a0-bfa0-76375c0742ca" width="180" alt="App Store">
</a>
<a href="https://www.websoso.kr">
    <img src="https://github.com/user-attachments/assets/ca18711b-bc6a-4408-b15a-1f9a34d7108a" width="180" alt="Website">
</a>

</div>

<br/>

## 📖 웹소소는 어떤 앱인가요

웹소소는 대학생 연합 IT 벤처 창업 동아리 SOPT 33기 앱잼에서 시작한 **웹소설 리뷰 및 커뮤니티 서비스**입니다. (2023.12.17 ~)<br/>
웹소설을 막 시작한 독자는 **쉽게 발견**하고, 즐겨 읽는 독자는 **감상을 즐겁게 나눌 수 있도록** 돕습니다.

<img src="https://github.com/user-attachments/assets/288fe84d-eb53-4ac6-a7ca-36ffd7fd9367">

| 이럴 때 | 웹소소에서는 |
| --- | --- |
| **읽은 작품을 한곳에 모으고 싶을 때** | 플랫폼에 상관없이 평가하고, 읽기 상태·날짜·매력포인트·키워드를 기록해요 |
| **웹소설 이야기를 하고 싶을 때** | 감상을 남기고, '소소한수다'에서 다른 독자와 이야기해요 |
| **무엇을 읽을지 고민될 때** | 장르·연재 상태·별점·키워드로 찾고, 선호 장르에 맞춰 추천받아요 |
| **내 취향이 궁금할 때** | 남긴 평가로 장르와 작품 취향을 확인해요 |

<br/>

## 🤔 왜 다시 만들었나요

기능이 빠르게 늘면서 화면, 비즈니스 로직, 네트워크 코드가 섞였습니다.<br/>
작은 변경도 영향 범위를 예측하기 어려웠고, 문구 하나를 확인할 때도 앱 전체를 빌드해야 했습니다.

| | V1 | V2 |
| --- | --- | --- |
| **구조** | 단일 앱 타깃 | Tuist 기반 멀티 모듈 |
| **UI** | UIKit + RxSwift | SwiftUI + Observation |
| **비동기** | RxSwift | Swift Concurrency |
| **화면 확인** | 앱 전체 빌드 | Feature별 Demo 앱 |
| **테스트** | 없음 | Domain 중심의 Swift Testing |

<br/>

## 🏗 구조

```mermaid
flowchart TD
    App["App<br/>의존성 조립 · 화면 전환"] --> Feature["Feature<br/>화면 · ViewModel"]
    App --> Data["Data<br/>API · 저장 구현"]
    Feature --> UI["UI<br/>공통 디자인"]
    Feature --> Domain["Domain<br/>비즈니스 로직"]
    Data --> Domain
    Data --> Core["Core<br/>통신 등 기반 기술"]
```

- **Feature와 Data는 서로를 모릅니다.** 둘 다 Domain에만 의존해, 화면이나 API가 바뀌어도 비즈니스 로직은 그대로입니다.
- **의존 방향은 자동으로 검사합니다.** PR마다 `ArchLint`가 규칙에 어긋난 의존을 찾아냅니다.

<sub>주요 의존 관계만 표시했습니다.</sub>

<details>
<summary><b>모듈 48개 전체 보기</b></summary>
<br/>

| 레이어 | 모듈 |
| --- | --- |
| **Feature** (13) | Collection, Feed, Home, Keyword, Library, Notification, NovelDetail, NovelReview, Onboarding, Search, Setting, Splash, UserPage |
| **Domain** (14) | Auth, Base, Collection, Comment, Feed, Notification, Novel, NovelReview, Profile, Recommendation, Search, Setting, Social, Splash |
| **Data** (14) | Domain과 같은 이름으로 구성 |
| **Core** (5) | Analytics, Keychain, Logger, Networking, PushAuthorization |
| **UI** (2) | DesignSystem, WSSComponent |

</details>

<br/>

## 🧪 테스트는 기능 명세입니다

테스트 이름을 자연어로 써서, 코드를 열지 않아도 기능의 규칙을 읽을 수 있게 합니다.

```swift
@Test("탈퇴 이유는 80자까지 그대로 저장된다")
@Test("탈퇴 이유가 80자를 넘으면 앞 80자만 남는다")
```

- 테스트 이름을 모아 모듈별 명세서([`TEST_SPEC.md`](Projects/Domain/AuthDomain/TEST_SPEC.md))를 자동으로 만듭니다.
- PR마다 GitHub Actions가 영향받는 모듈의 테스트를 실행합니다.
- Domain 모듈부터 이 방식으로 차례로 다시 쓰고 있습니다. 자세한 기준은 [테스트 가이드](docs/TESTING.md)에 있습니다.

<br/>

## ⚖️ 기술 스택

| 구분 | 사용 기술 |
| --- | --- |
| **Language / UI** | Swift, SwiftUI (iOS 17.0+) |
| **Architecture** | Clean Architecture, Tuist 멀티 모듈 |
| **Test / CI·CD** | Swift Testing, GitHub Actions, fastlane |
| **Library** | KakaoSDK, Firebase Messaging, Amplitude, Clarity, Lottie |

<br/>

## 🧑‍💻 Contributors

<table>
  <tr>
    <td align="center">
      <a href="https://github.com/Guryss"><img src="https://avatars.githubusercontent.com/u/102604192?v=4" width="100px;" alt=""/><br/><sub><b>최서연</b></sub></a>
    </td>
    <td align="center">
      <a href="https://github.com/Naknakk"><img src="https://avatars.githubusercontent.com/u/87518742?v=4" width="100px;" alt=""/><br/><sub><b>이윤학</b></sub></a>
    </td>
    <td align="center">
      <a href="https://github.com/onesunny2"><img src="https://avatars.githubusercontent.com/u/162902591?v=4" width="100px;" alt=""/><br/><sub><b>이원선</b></sub></a>
    </td>
  </tr>
</table>

<br/>

## 🔗 더 보기

- [아키텍처](docs/ARCHITECTURE.md) · [개발 환경과 빌드](docs/BUILD_AND_TEST.md) · [협업 방식](docs/WORKFLOW.md)
- [WSS-iOS (V1)](https://github.com/Team-WSS/WSS-iOS) — 기존 프로젝트
- [웹소소 공식 사이트](https://www.websoso.kr)
- [App Store](https://apps.apple.com/kr/app/%EC%9B%B9%EC%86%8C%EC%86%8C-%EC%9B%B9%EC%86%8C%EC%84%A4%EB%8F%84-%EC%86%8C%EC%84%A4%EC%9D%B4%EB%8B%A4/id6738299124)
