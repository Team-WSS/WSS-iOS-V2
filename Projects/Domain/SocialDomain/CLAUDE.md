<!-- 모듈 가이드. 이 모듈 작업 시 상위 Projects/Domain/CLAUDE.md(레이어 규칙)와 함께 자동 로드됨. -->
# SocialDomain

소셜 안전 도메인 — **차단(Block)** + **신고(Report)**.

- 식별자: `ModuleType.domain(.social)` / 의존: `BaseDomain`

## 핵심 시나리오

- **차단**: `blockUser(id: UserID)` / `loadBlockedUsers() -> [BlockedUser]` / `unblockUser(id: BlockID)`.
- **신고**: 피드/댓글 각각에 대해 스포일러·부적절 4종 (`reportSpoilerFeed`, `reportImproperFeed`, `reportSpoilerComment`, `reportImproperComment`).

## 주의사항 (작업 중 발견 시 누적)

- ⚠️ **차단은 `UserID`로, 차단 해제는 `BlockID`로** 한다 (차단 시 생성된 차단 레코드 ID). 둘을 혼동하지 말 것.
- 댓글 신고는 `feedID` + `commentID` 둘 다 필요.
- **신고 4종(계약·UseCase)은 `RepositoryError`가 아니라 `ReportError`를 던진다**(#321). 신고에만 있는 실패
  `.alreadyReported`(이미 같은 종류로 신고함, 서버 `REPORT-002`/`REPORT-004`)를 여기 두고, 그 밖의 실패는
  `.repository(RepositoryError)`로 감싼다(`FeedDomain.SubmitFeedError` 모양 — 공용 에러는 ArchLint가 고정).
  피드/댓글 구분은 이 값에 없다 — 호출부가 `commentID` 유무로 이미 알아 화면이 문구를 가른다. ⚠️ 화면이 공용
  처리(세션 만료 → 로그인 등)를 `error as? RepositoryError`로 판별한다면 **`.repository(let error)`를 풀어서**
  넘겨야 한다 — `ReportError`째 넘기면 캐스트가 실패해 공용 처리가 조용히 빠진다.
