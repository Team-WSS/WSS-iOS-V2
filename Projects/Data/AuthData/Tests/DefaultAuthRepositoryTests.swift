import Foundation
import Testing
@testable import AuthData
@testable import AuthDataTesting
import AuthDomain
import BaseData
import BaseDomain
import Logger
import Networking

@Suite("DefaultAuthRepository")
struct DefaultAuthRepositoryTests {

    // MARK: - Helpers

    private func makeRepository(
        service: MockAuthService = MockAuthService(),
        tokenStore: MockTokenStore = MockTokenStore(),
        deviceIdentifierStore: MockDeviceIdentifierStore = MockDeviceIdentifierStore(),
        appStorage: MockAppStorage = MockAppStorage(),
        logger: DataLogger? = nil
    ) -> DefaultAuthRepository {
        DefaultAuthRepository(
            service: service,
            tokenStore: tokenStore,
            deviceIdentifierStore: deviceIdentifierStore,
            appStorage: appStorage,
            logger: logger
        )
    }

    /// 로그아웃·탈퇴가 지워야 하는 사용자 스코프 캐시를 미리 채운 저장소를 만든다.
    private func makeAppStorageWithUserCache() -> MockAppStorage {
        let appStorage = MockAppStorage()
        appStorage.set(.userID, 1)
        appStorage.set(.nickname, "이전사용자")
        appStorage.set(.characterID, 2)
        appStorage.set(.gender, "F")
        appStorage.set(.birthYear, 1999)
        appStorage.set(.myLibraryFilter, Data())
        return appStorage
    }

    private func expectUserScopedCacheCleared(_ appStorage: MockAppStorage) {
        #expect(appStorage.get(.userID) == nil)
        #expect(appStorage.get(.nickname) == nil)
        #expect(appStorage.get(.characterID) == nil)
        #expect(appStorage.get(.gender) == nil)
        #expect(appStorage.get(.birthYear) == nil)
        #expect(appStorage.get(.myLibraryFilter) == nil)
    }

    private func makeDataLogger(underlying: Logger) -> DataLogger {
        DataLogger(moduleName: "AuthData", underlying: underlying)
    }

    private func makeLoginSuccessResponse(
        accessToken: String = "access",
        refreshToken: String = "refresh",
        isRegister: Bool = true
    ) -> LoginSuccessResponse {
        LoginSuccessResponse(
            accessToken: accessToken,
            refreshToken: refreshToken,
            isRegister: isRegister
        )
    }

    // MARK: - login

    @Test("Apple 로그인 성공 시 postAppleLogin 호출 및 토큰 저장")
    func loginWithAppleCredentialSucceeds() async throws {
        let service = MockAuthService()
        let tokenStore = MockTokenStore()
        service.postAppleLoginResult = .success(makeLoginSuccessResponse(
            accessToken: "appleAccess",
            refreshToken: "appleRefresh",
            isRegister: false
        ))

        let sut = makeRepository(service: service, tokenStore: tokenStore)
        let result = try await sut.login(with: .apple(authorizationCode: "code", idToken: "token"))

        #expect(service.requestedAppleLogin?.authorizationCode == "code")
        #expect(service.requestedAppleLogin?.idToken == "token")
        #expect(tokenStore.savedAccessToken == "appleAccess")
        #expect(tokenStore.savedRefreshToken == "appleRefresh")
        #expect(result == NeedOnboarding(value: true))
    }

    @Test("Kakao 로그인 성공 시 postKakaoLogin 호출 및 토큰 저장")
    func loginWithKakaoCredentialSucceeds() async throws {
        let service = MockAuthService()
        let tokenStore = MockTokenStore()
        service.postKakaoLoginResult = .success(makeLoginSuccessResponse(
            accessToken: "kakaoAccess",
            refreshToken: "kakaoRefresh",
            isRegister: true
        ))

        let sut = makeRepository(service: service, tokenStore: tokenStore)
        let result = try await sut.login(with: .kakao(accessToken: "kakaoToken"))

        #expect(service.requestedKakaoLoginHeader?.accessToken == "kakaoToken")
        #expect(tokenStore.savedAccessToken == "kakaoAccess")
        #expect(tokenStore.savedRefreshToken == "kakaoRefresh")
        #expect(result == NeedOnboarding(value: false))
    }

    @Test("로그인 성공 시 이전 세션의 사용자 스코프 캐시를 먼저 지운다")
    func loginClearsStaleUserScopedCache() async throws {
        let service = MockAuthService()
        service.postKakaoLoginResult = .success(makeLoginSuccessResponse())
        let appStorage = makeAppStorageWithUserCache()

        let sut = makeRepository(service: service, appStorage: appStorage)
        _ = try await sut.login(with: .kakao(accessToken: "kakaoToken"))

        expectUserScopedCacheCleared(appStorage)
    }

    @Test("로그인 실패 시 사용자 스코프 캐시를 보존한다")
    func loginFailureKeepsUserScopedCache() async {
        let service = MockAuthService()
        service.postKakaoLoginResult = .failure(NetworkingError.responseFailure(code: 500, body: nil))
        let appStorage = makeAppStorageWithUserCache()

        let sut = makeRepository(service: service, appStorage: appStorage)
        _ = try? await sut.login(with: .kakao(accessToken: "kakaoToken"))

        #expect(appStorage.get(.nickname) == "이전사용자")
        #expect(appStorage.removedKeys.isEmpty)
    }

    @Test("로그인 성공 시 서버 isRegister(가입 완료)를 로컬에 저장한다(#257)")
    func loginStoresIsRegisteredWhenRegistered() async throws {
        let service = MockAuthService()
        service.postKakaoLoginResult = .success(makeLoginSuccessResponse(isRegister: true))
        let appStorage = MockAppStorage()

        let sut = makeRepository(service: service, appStorage: appStorage)
        _ = try await sut.login(with: .kakao(accessToken: "kakaoToken"))

        #expect(appStorage.get(.isRegistered) == true)
    }

    @Test("로그인 시 isRegister가 false면 로컬에 false로 저장한다 — 온보딩 미완료 유저(#257)")
    func loginStoresIsRegisteredFalseWhenNewUser() async throws {
        let service = MockAuthService()
        service.postAppleLoginResult = .success(makeLoginSuccessResponse(isRegister: false))
        // 이전 세션 값(캐시 정리 대상)이 남아 있어도 로그인이 새 값으로 덮어써야 한다.
        let appStorage = makeAppStorageWithUserCache()

        let sut = makeRepository(service: service, appStorage: appStorage)
        _ = try await sut.login(with: .apple(authorizationCode: "code", idToken: "token"))

        #expect(appStorage.get(.isRegistered) == false)
    }

    @Test("NetworkingError를 AuthError로 올바르게 변환한다")
    func translatesNetworkingErrorToAuthError() async {
        let cases: [(error: NetworkingError, expected: AuthError)] = [
            (.responseFailure(code: 400, body: nil), .invalidCredential),
            (.responseFailure(code: 499, body: nil), .invalidCredential),
            (.responseFailure(code: 500, body: nil), .providerUnavailable),
            (.responseFailure(code: 599, body: nil), .providerUnavailable),
            (.unknown(MockError.sample), .networkUnavailable),
            (.decoding, .invalidData),
        ]

        for (networkingError, expectedAuthError) in cases {
            let service = MockAuthService()
            service.postAppleLoginResult = .failure(networkingError)
            let sut = makeRepository(service: service)

            await #expect(throws: expectedAuthError) {
                _ = try await sut.login(with: .apple(authorizationCode: "code", idToken: "token"))
            }
        }
    }

    @Test("알 수 없는 에러 발생 시 unknown AuthError 반환")
    func throwsUnknownOnUnexpectedError() async {
        let service = MockAuthService()
        service.postAppleLoginResult = .failure(MockError.sample)
        let sut = makeRepository(service: service)

        await #expect(throws: AuthError.unknown) {
            _ = try await sut.login(with: .apple(authorizationCode: "code", idToken: "token"))
        }
    }

    // MARK: - logout

    @Test("로그아웃 성공 시 요청 완료 후 성공 로그를 남긴다")
    func logoutSucceedsAndLogsSuccess() async throws {
        let service = MockAuthService()
        let tokenStore = MockTokenStore()
        try tokenStore.saveRefreshToken("refresh")
        let deviceIdentifierStore = MockDeviceIdentifierStore(deviceIdentifier: "device")
        let logger = MockLogger()

        let sut = makeRepository(
            service: service,
            tokenStore: tokenStore,
            deviceIdentifierStore: deviceIdentifierStore,
            logger: makeDataLogger(underlying: logger)
        )

        try await sut.logout()

        #expect(service.requestedLogout?.refreshToken == "refresh")
        #expect(service.requestedLogout?.deviceIdentifier == "device")
        #expect(logger.debugMessages.contains { $0.contains("logout succeeded") })
    }

    @Test("로그아웃 성공 시 사용자 스코프 캐시(userID·닉네임·캐릭터·성별·출생년도·서재 필터)를 모두 지운다")
    func logoutClearsUserScopedCache() async throws {
        let tokenStore = MockTokenStore()
        try tokenStore.saveRefreshToken("refresh")
        let appStorage = makeAppStorageWithUserCache()

        let sut = makeRepository(
            tokenStore: tokenStore,
            deviceIdentifierStore: MockDeviceIdentifierStore(deviceIdentifier: "device"),
            appStorage: appStorage
        )

        try await sut.logout()

        expectUserScopedCacheCleared(appStorage)
    }

    @Test("로그아웃 성공 시 isRegistered도 지운다(#257)")
    func logoutClearsIsRegistered() async throws {
        let tokenStore = MockTokenStore()
        try tokenStore.saveRefreshToken("refresh")
        let appStorage = MockAppStorage()
        appStorage.set(.isRegistered, true)

        let sut = makeRepository(
            tokenStore: tokenStore,
            deviceIdentifierStore: MockDeviceIdentifierStore(deviceIdentifier: "device"),
            appStorage: appStorage
        )

        try await sut.logout()

        #expect(appStorage.get(.isRegistered) == nil)
    }

    @Test("로그아웃 요청 실패 시 사용자 스코프 캐시를 보존한다")
    func logoutFailureKeepsUserScopedCache() async {
        let service = MockAuthService()
        service.postLogoutResult = .failure(NetworkingError.responseFailure(code: 500, body: nil))
        let tokenStore = MockTokenStore()
        try? tokenStore.saveRefreshToken("refresh")
        let appStorage = makeAppStorageWithUserCache()

        let sut = makeRepository(
            service: service,
            tokenStore: tokenStore,
            deviceIdentifierStore: MockDeviceIdentifierStore(deviceIdentifier: "device"),
            appStorage: appStorage
        )

        await #expect(throws: RepositoryError.serverUnavailable) {
            try await sut.logout()
        }

        #expect(appStorage.get(.nickname) == "이전사용자")
        #expect(appStorage.removedKeys.isEmpty)
    }

    @Test("로그아웃 요청 실패 시 성공 로그를 남기지 않는다")
    func logoutFailureDoesNotLogSuccess() async {
        let service = MockAuthService()
        service.postLogoutResult = .failure(NetworkingError.responseFailure(code: 500, body: nil))
        let tokenStore = MockTokenStore()
        try? tokenStore.saveRefreshToken("refresh")
        let deviceIdentifierStore = MockDeviceIdentifierStore(deviceIdentifier: "device")
        let logger = MockLogger()

        let sut = makeRepository(
            service: service,
            tokenStore: tokenStore,
            deviceIdentifierStore: deviceIdentifierStore,
            logger: makeDataLogger(underlying: logger)
        )

        await #expect(throws: RepositoryError.serverUnavailable) {
            try await sut.logout()
        }
        #expect(logger.debugMessages.isEmpty)
    }

    // MARK: - withdraw

    @Test("회원 탈퇴 성공 시 성공 로그를 남긴다")
    func withdrawSucceedsAndLogsSuccess() async throws {
        let service = MockAuthService()
        let logger = MockLogger()
        let sut = makeRepository(
            service: service,
            logger: makeDataLogger(underlying: logger)
        )
        var draft = WithdrawalReasonDraft()
        draft.setOption(.notFrequentlyUsed)

        try await sut.withdraw(draft: draft)

        #expect(service.requestedWithdraw?.reason == "자주 사용하지 않아서")
        #expect(logger.debugMessages.contains { $0.contains("withdraw succeeded") })
    }

    @Test("탈퇴 사유를 고르지 않으면 서버에 요청하지 않고 토큰을 유지한 채 invalidData를 던진다")
    func withdrawWithoutReasonThrowsInvalidData() async throws {
        let service = MockAuthService()
        let tokenStore = MockTokenStore()
        try tokenStore.saveRefreshToken("refresh")
        let sut = makeRepository(service: service, tokenStore: tokenStore)

        await #expect(throws: RepositoryError.invalidData) {
            try await sut.withdraw(draft: WithdrawalReasonDraft())
        }

        #expect(service.requestedWithdraw == nil)
        #expect(tokenStore.savedRefreshToken == "refresh")
    }

    @Test("회원 탈퇴 성공 시 사용자 스코프 캐시를 모두 지운다")
    func withdrawClearsUserScopedCache() async throws {
        let appStorage = makeAppStorageWithUserCache()
        let sut = makeRepository(appStorage: appStorage)
        var draft = WithdrawalReasonDraft()
        draft.setOption(.notFrequentlyUsed)

        try await sut.withdraw(draft: draft)

        expectUserScopedCacheCleared(appStorage)
    }

    @Test("회원 탈퇴 성공 시 isRegistered도 지운다(#257)")
    func withdrawClearsIsRegistered() async throws {
        let appStorage = MockAppStorage()
        appStorage.set(.isRegistered, true)
        let sut = makeRepository(appStorage: appStorage)
        var draft = WithdrawalReasonDraft()
        draft.setOption(.notFrequentlyUsed)

        try await sut.withdraw(draft: draft)

        #expect(appStorage.get(.isRegistered) == nil)
    }

    @Test("회원 탈퇴 성공 시 온보딩 힌트 확인 기록을 모두 지워 재가입하면 다시 보이게 한다(#283)")
    func withdrawResetsOnboardingHints() async throws {
        let appStorage = MockAppStorage()
        let hintRepository = DefaultOnboardingHintRepository(appStorage: appStorage)
        OnboardingHint.allCases.forEach { hintRepository.markSeen($0) }
        let sut = makeRepository(appStorage: appStorage)
        var draft = WithdrawalReasonDraft()
        draft.setOption(.notFrequentlyUsed)

        try await sut.withdraw(draft: draft)

        #expect(OnboardingHint.allCases.allSatisfy { !hintRepository.hasSeen($0) })
    }

    @Test("로그아웃 성공 시 온보딩 힌트 확인 기록은 남긴다(#283)")
    func logoutKeepsOnboardingHints() async throws {
        let appStorage = MockAppStorage()
        let hintRepository = DefaultOnboardingHintRepository(appStorage: appStorage)
        OnboardingHint.allCases.forEach { hintRepository.markSeen($0) }
        let tokenStore = MockTokenStore()
        try tokenStore.saveRefreshToken("refresh")
        let sut = makeRepository(
            tokenStore: tokenStore,
            deviceIdentifierStore: MockDeviceIdentifierStore(deviceIdentifier: "device"),
            appStorage: appStorage
        )

        try await sut.logout()

        #expect(OnboardingHint.allCases.allSatisfy { hintRepository.hasSeen($0) })
    }

    // MARK: - syncAppleCredential

    @Test("Apple 계정 연동 성공 시 성공 로그를 남긴다")
    func syncAppleCredentialSucceedsAndLogsSuccess() async throws {
        let service = MockAuthService()
        let logger = MockLogger()
        let sut = makeRepository(
            service: service,
            logger: makeDataLogger(underlying: logger)
        )
        let credential = AppleSyncCredential(
            authorizationCode: "code",
            idToken: "idToken"
        )

        try await sut.syncAppleCredential(credential)

        #expect(service.requestedAppleSync?.authorizationCode == "code")
        #expect(service.requestedAppleSync?.idToken == "idToken")
        #expect(logger.debugMessages.contains { $0.contains("syncAppleCredential succeeded") })
    }
}

/// remove 호출까지 추적하는 인메모리 저장소 — 로그아웃·탈퇴의 사용자 캐시 정리 검증용.
/// `set(nil)`도 삭제로 다뤄 `UserDefaultsStorage`의 실제 의미와 맞춘다(BaseData/CLAUDE.md 주의사항).
private final class MockAppStorage: AppStorage, @unchecked Sendable {
    private var values: [String: Any] = [:]
    private(set) var removedKeys: [String] = []

    func get<V>(_ key: StorageKey<V>) -> V? {
        values[key.rawValue] as? V
    }

    func set<V>(_ key: StorageKey<V>, _ value: V?) {
        if let value {
            values[key.rawValue] = value
        } else {
            values.removeValue(forKey: key.rawValue)
        }
    }

    func remove<V>(_ key: StorageKey<V>) {
        values.removeValue(forKey: key.rawValue)
        removedKeys.append(key.rawValue)
    }
}

private final class MockLogger: Logger {
    private(set) var debugMessages: [String] = []
    private(set) var infoMessages: [String] = []
    private(set) var errorMessages: [String] = []

    func debug(_ message: String) {
        debugMessages.append(message)
    }

    func info(_ message: String) {
        infoMessages.append(message)
    }

    func error(_ message: String) {
        errorMessages.append(message)
    }
}
