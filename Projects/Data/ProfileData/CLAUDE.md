<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Data/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# ProfileData

`ProfileDomain.ProfileRepository` 구현 — 프로필 등록/조회/수정, 닉네임·선호·계정·공개범위. (DTO가 가장 많음)

- 식별자: `ModuleType.data(.profile)` / 의존: `ProfileDomain`, `BaseDomain`, `BaseData`, `Networking`, `Logger`
- 진입점: `ProfileDataFactory.makeProfileRepository(client:localStorage:logger:)`

## 핵심 시나리오

- **로컬+서버 혼합 구현**: Factory가 `localStorage: AppStorage`를 받는다. 일부 필드(userID/닉네임/성별/프로필캐릭터ID)는 userDefaults에서 읽고/쓰고, 나머지는 서버에서. (도메인 `ProfileRepository` 주석이 어느 게 로컬인지 명시)
- `ProfileTarget`(.me/.user)에 따라 userID 출처 분기.

## 주의사항 (작업 중 발견 시 누적)

- ⚠️ **프로필 편집 초안(`profileDraft`)은 앱이 모르는 장르를 건너뛰고, 저장(`updateProfile`)은 그 목록을 그대로 다시 보낸다** — 즉 앱이 모르는 선호 장르는 편집 저장 한 번으로 서버에서도 빠진다. 모르는 장르는 편집 화면에서 고를 수도 없어 감수한 동작이니, 장르가 늘면 앱을 먼저 맞추는 게 원칙이다. 장르 통계(`genrePreferences`)도 같은 이유로 모르는 장르만 빼고 돌려준다.
- **장르 통계 조회(`GET /users/{id}/preferences/genres`)는 항상 `contentType=ALL`을 붙인다**(`GenrePreferencesQuery.allContentTypes`) — 서버는 이 값으로 **장르 범위**를 정해서, 생략·`NOVEL`이면 소설 장르 9개만, `WEBTOON`이면 12개(현판·라노벨 제외), `ALL`이면 14개 전체를 준다. 앱은 장르를 작품 유형과 상관없이 한 목록으로 다루기로 해서(이슈 #329 임의 결정) `ALL` 고정이다 — 빼면 웹툰 확장 장르 배지가 마이페이지 통계에서 조용히 사라진다.
- 로컬/서버 책임이 메서드마다 다름 → 수정 전 `DefaultProfileRepository`에서 해당 메서드가 localStorage를 쓰는지 확인.
- `GenrePreferences`(DTO) DTO의 `genreImage`는 더 이상 매핑에 쓰이지 않는 죽은 필드다 — `GenrePreference`(Domain)가 서버 이미지 URL 대신 `NovelGenre`의 로컬 에셋(`WSSComponent`)을 쓰도록 바뀌었기 때문. 디코딩만 하고 의도적으로 버림.
- `ProfileAvatar.avatarProfileLine`(→ `ProfileCharacter.line`)은 `"%s"` 자리표시자를 포함한 포맷 문자열이다(서버가 그대로 내려줌) — 닉네임 치환은 매퍼가 아니라 소비하는 Feature 쪽 책임이니 `profileAvatars(from:)`에서 임의로 치환하지 말 것.
- `ProfileAvatarResponse.avatarProfiles` 배열은 **열 우선(2행 그리드 기준 왼 위→왼 아래→오른쪽 위→오른쪽 아래) 순서**로 내려온다 — `profileAvatars(from:)`는 `.map`으로 순서를 그대로 보존한다. 행 우선으로 다시 정렬하지 말 것(그리드 표시용 재배치는 소비 측 책임).
- `PATCH /profile`(`UpdateProfileRequest`)은 **바뀐 필드만 값을 보내고 나머지는 `nil`**로 보내야 한다(서버가 `nil`을 "변경 없음"으로 해석). `updateProfile(_:)`이 `ProfileDraft`의 `isNicknameChanged`/`isCharacterChanged`/`isIntroductionChanged`로 각 필드를 개별 게이팅하는 이유. **`genrePreferences`만 예외** — 서버가 `null`을 허용하지 않아, 장르가 안 바뀌었어도 매 호출마다 현재 전체 목록을 그대로 보내야 한다(DTO 타입도 `[String]`으로 non-optional). 저장 호출 자체를 스킵하는 가드도 소개/장르뿐 아니라 닉네임·캐릭터 변경까지 포함해야 한다 — 하나라도 빠지면 그 필드 변경이 조용히 유실된다.
- **타 유저 비공개 프로필(`USER-015`) 감지는 공용 `NetworkingError.toRepositoryError()`(BaseData)가 아니라 `fetchGenrePreferences`/`fetchNovelPreferences`의 `catch let error as NetworkingError` 안에서 개별로** `body?.code == "USER-015"` → `ProfileAccessError.privateProfile`을 throw한다(HTTP 상태 코드는 안 봄, #321 전엔 `RepositoryError.privateProfile`). 그 밖의 실패는 `.repository(...)`로 감싼다 — `DefaultProfileRepositoryTests`에 USER-015·감싸기 테스트가 있다 — 이 코드는 "타 유저 조회" 두 메서드에만 의미가 있어 공용 변환기를 건드리지 않기로 했다(UserPageFeature #172).
- **존재하지 않는/탈퇴한 유저(`USER-018`) 감지도 같은 방식** — `fetchUserProfile`의 `catch let error as NetworkingError`에서 `body?.code == "USER-018"` → `RepositoryError.notFound`을 throw한다(#222 V1 parity). UserPageFeature가 이 `.notFound`를 "존재하지 않는 유저예요" 전용 화면으로 분기해(일반 로드 실패=`NetworkErrorView` 재시도와 구분) 재시도 무한반복 회귀를 막는다. USER-015와 달리 프로필 조회 메서드에만 붙인 이유: 유저 페이지 로드가 프로필을 먼저 `await`하므로 그 지점에서 잡으면 충분(장르·작품취향까지 붙일 필요 없음).
- **`registerProfile` 성공 시 `localStorage.set(.isRegistered, true)`로 온보딩 완료를 기록한다(#257).** 이 서버 호출이 서버 측 `isRegister`를 true로 바꾸는 시점이라 여기가 정확한 로컬 반영 지점이다 — 로그인 때 AuthData가 false로 심고, 여기서 true로 올리며, 다음 콜드 스타트에 SplashData 부트스트랩 게이트가 이 값을 읽어 홈/인트로를 가른다(한 키를 세 모듈이 나눠 만지는 크로스 모듈 결합 — `registerProfile`만 보면 이 auth/온보딩 플래그를 건드리는 게 안 보인다). 다른 로컬 캐시와 동일하게 `service.postRegisterProfile` **성공 뒤에만** 쓴다.
- **`ProfileMapper.profile(from:)`(`fetchUserProfile`이 씀)의 `genrePreferences` 매핑은 `try?`(`compactMap`)로
  관대하게 처리한다**(#255 QA) — 이 필드는 `UserPageFeature`가 실제로 안 쓰는 죽은 값이다(장르 뱃지는
  `fetchGenrePreferences`라는 **다른** 엔드포인트로 채움). `try`로 엄격 매핑하면 서버가 이 화면이 모르는
  장르 문자열 하나만 보내도 `MappingError`로 **전체 프로필 매핑이 실패**해, 정작 필요한 닉네임/소개/이미지까지
  못 쓰게 된다(실측으로 재현되진 않았으나 비공개 유저 상단 정보 노출 버그를 고치며 방어적으로 함께 고침
  — `UserPageFeature/CLAUDE.md`의 "비공개 프로필" 항목 참고). 새로 이 응답에 필드를 추가로 매핑할 때
  **실제로 화면이 쓰는 값만 엄격(`try`)하게, 안 쓰는 값은 관대(`try?`)하게** 매핑할 것.
- ⚠️ **로컬 캐시(닉네임/캐릭터ID) 쓰기는 반드시 `service.putProfile(request)` 성공 뒤에 한다.** `updateProfile(_:)`이 한때 이 두 `localStorage.set`을 PATCH 요청 **이전**에(성공 여부와 무관하게) 실행했었다 — 요청이 실패해도 로컬 캐시는 이미 새 값으로 덮어써진 채 롤백되지 않아, `MyPageEditView`(로컬 `characterID` 기준 아바타)와 `MypageView`(서버 `/profile` 응답 기준 아바타)가 서로 다른 캐릭터를 보여주는 버그로 이어졌다(#185). `saveAccountInfo(_:)`처럼 "서버 확정 후에만 로컬 갱신" 순서를 지킬 것 — 로컬+서버 혼합 필드를 새로 추가할 때도 같은 순서를 따를 것.
