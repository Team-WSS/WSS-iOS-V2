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

> 웹소소는 대학생 연합 IT 벤처 창업 동아리 SOPT 33기 장기 해커톤 앱잼에서 시작한 **웹소설 리뷰 및 커뮤니티 서비스**입니다.<br/>
> 웹소설을 막 시작한 독자는 쉽게 발견하고, 즐겨 읽는 독자는 감상을 즐겁게 나눌 수 있도록 돕습니다.

<img width="10854" height="2622" alt="Frame 1618873834" src="https://github.com/user-attachments/assets/5130dc61-e770-4648-b77f-98cada11d455" />

> **웹소설도 소설이다! 흩어져 있던 웹소설 기록들, 한 곳에 모아보세요.**

**Chapter 01. Archive**<br/>
여러 플랫폼의 웹소설을 한 곳에 저장하고, 보는 중 · 봤어요 · 하차로 읽기 상태를 관리해요.<br/>
별점, 날짜, 매력 포인트, 키워드도 함께 기록할 수 있어요.

**Chapter 02. Write**<br/>
짧은 메모부터 심도 깊은 리뷰까지 남기고, 다른 웹소설 독자들과 감상을 나눠요.<br/>
나만 보는 비공개 기록도 작성할 수 있어요.

**Chapter 03. Analyze**<br/>
마이페이지에서 내 웹소설 취향을 파악하고, 선호 장르를 바탕으로 추천받아요.<br/>
원하는 조건으로 웹소설을 탐색할 수도 있어요.

<br/>
<br/>

## 🤔 왜 V2를 만들었나요

기능이 빠르게 늘면서 화면, 비즈니스 로직, 네트워크 코드가 한 타깃 안에서 섞였습니다. 그 결과 작은 수정도 점점 부담스러워졌습니다.

- **확인이 느렸습니다.** 문구 하나를 고쳐도 앱 전체를 빌드해야 해서, 화면을 확인하기까지 3~4분이 걸렸습니다.
- **영향 범위를 알기 어려웠습니다.** 한 곳을 고치면 어디까지 영향을 주는지 예측하기 힘들었습니다.
- **안심하고 바꾸기 어려웠습니다.** 테스트가 없어, 고친 뒤에도 기존 기능이 그대로인지 직접 확인해야 했습니다.

그래서 코드를 조금씩 고치는 대신, **안심하고 바꿀 수 있는 구조**를 목표로 앱을 다시 만들었습니다.<br/>
한 번에 모두 옮기지 않고, 기반이 되는 Core · Domain · Data를 먼저 안정화한 뒤 기능을 하나씩 App에 연결했습니다.

<br/>
<br/>

## ✨ 무엇이 좋아졌나요

| | V1 | V2 | 좋아진 점 |
| --- | --- | --- | --- |
| **구조** | 단일 앱 타깃 | Tuist 기반 멀티 모듈 | 수정할 곳과 영향 범위가 분명함 |
| **화면 확인** | 앱 전체 빌드 | Feature별 Demo 앱 | 고친 기능만 빌드해 바로 확인 |
| **비즈니스 로직** | 화면과 데이터 코드에 섞임 | Domain으로 분리 | 화면 없이도 규칙을 테스트 |
| **UI · 비동기** | UIKit, RxSwift | SwiftUI, Swift Concurrency | 외부 라이브러리 대신 Apple 기본 기술 사용 |

```mermaid
flowchart TD
    App["App<br/>의존성 조립 · 화면 전환"] --> Feature["Feature<br/>화면 · ViewModel"]
    App --> Data["Data<br/>API · 저장 구현"]
    Feature --> UI["UI<br/>공통 디자인"]
    Feature --> Domain["Domain<br/>비즈니스 로직"]
    Data --> Domain
    Data --> Core["Core<br/>통신 등 기반 기술"]
```

Feature와 Data는 서로를 모르고, 둘 다 Domain에만 의존합니다. 이 방향은 PR마다 자동으로 검사합니다.<br/>
더 자세한 내용은 [아키텍처 문서](docs/ARCHITECTURE.md)에서 볼 수 있습니다.


 <br/>
 <br/>

## 🧪 지금은 여기에 힘쓰고 있어요

> **AI가 코드를 쓰고, 사람은 테스트를 보고 믿는다.**

AI와 함께 개발하면서 사람이 모든 구현 코드를 읽는 일이 병목이 되었습니다.<br/>
그래서 **테스트를 기능 명세로** 삼았습니다. 테스트 이름만 읽어도 기능이 어떻게 동작하는지 알 수 있습니다.

```swift
@Test("소개글은 50자까지만 입력된다")
@Test("소개글을 고쳤다가 처음대로 되돌리면 바뀐 것이 아니다")
```

1. **사람이 정합니다.** 어떤 규칙을 테스트할지 목록을 먼저 합의합니다.
2. **AI와 함께 만듭니다.** 합의한 목록대로 테스트를 작성합니다.
3. **도구가 검사합니다.** 자체 도구 `ArchLint`가 테스트 형식을 확인합니다.
4. **사람이 명세로 확인합니다.** 테스트 이름으로 자동 생성한 [`TEST_SPEC.md`](Projects/Domain/ProfileDomain/TEST_SPEC.md)를 PR에서 읽고, GitHub Actions 통과 여부를 확인합니다.

Domain 모듈부터 이 방식으로 차례로 다시 쓰고 있습니다. 기준은 [테스트 가이드](docs/TESTING.md)에 정리했습니다.

<br/>
<br/>



## ⚖️ 기술 스택

| 구분 | 사용 기술 |
| --- | --- |
| **Language / UI** | Swift, SwiftUI (iOS 17.0+) |
| **Architecture** | Clean Architecture, Tuist 멀티 모듈 |
| **Test / CI·CD** | Swift Testing, GitHub Actions, fastlane |
| **Library** | KakaoSDK, Firebase Messaging, Amplitude, Clarity, Google Mobile Ads, Lottie |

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

- [개발 환경과 빌드](docs/BUILD_AND_TEST.md) · [협업 방식](docs/WORKFLOW.md)
- [WSS-iOS (V1)](https://github.com/Team-WSS/WSS-iOS) — 기존 프로젝트
- [웹소소 공식 사이트](https://www.websoso.kr)
- [App Store](https://apps.apple.com/kr/app/%EC%9B%B9%EC%86%8C%EC%86%8C-%EC%9B%B9%EC%86%8C%EC%84%A4%EB%8F%84-%EC%86%8C%EC%84%A4%EC%9D%B4%EB%8B%A4/id6738299124)
