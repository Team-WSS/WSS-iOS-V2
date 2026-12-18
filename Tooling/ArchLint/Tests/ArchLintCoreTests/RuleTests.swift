import Testing
@testable import ArchLintCore

// 규칙별 자체 테스트 — "검사기가 계속 제대로 작동하는지" 자동 검증.
// 각 규칙을 소스 문자열에 돌려 위반을 단언한다(디스크 fixture 불필요).
// path는 스코프 판정에도 쓰이므로 실제와 같은 `/Projects/...` 형태로 준다.

private let featurePath = "/Projects/Feature/Sample/Sources/Sample.swift"
private let servicePath = "/Projects/Data/SampleData/Sources/Service/DefaultSampleService.swift"
private let domainManifest = "/Projects/Domain/SampleDomain/Project.swift"

@Suite("ArchLint 규칙 자체 검증")
struct RuleTests {

    // MARK: - ① vm-contract (네거티브, error)

    @Test("① @Published·ObservableObject 채택을 error로 잡는다")
    func vmContractCatchesBannedTokens() {
        let src = """
        import SwiftUI
        final class SampleViewModel: ObservableObject {
            @Published var count = 0
        }
        """
        let vs = lint(source: src, path: featurePath, rules: [VMContractRule()])
        #expect(vs.count == 2)
        #expect(vs.allSatisfy { $0.ruleID == "vm-contract" && $0.severity == .error })
    }

    @Test("① 주석 속 @Published는 오탐하지 않는다")
    func vmContractIgnoresComments() {
        let src = """
        // 예전엔 @Published 를 썼지만 이제 @Observable
        @Observable
        final class SampleViewModel { private(set) var state = 0 }
        """
        #expect(lint(source: src, path: featurePath, rules: [VMContractRule()]).isEmpty)
    }

    // MARK: - ② vm-observable-state (포지티브, error)

    @Test("② @Observable/state 없는 *ViewModel을 error로 잡는다")
    func vmPositiveCatchesMissing() {
        let src = "final class SampleViewModel { var count = 0 }"
        let vs = lint(source: src, path: featurePath, rules: [VMStateContractRule()])
        #expect(vs.count == 2) // @Observable 누락 + state 누락
        #expect(vs.allSatisfy { $0.ruleID == "vm-observable-state" && $0.severity == .error })
    }

    @Test("② @Observable + private(set) var state면 통과")
    func vmPositivePasses() {
        let src = """
        @Observable
        final class SampleViewModel {
            private(set) var state = State()
            private let dependency = 0
            struct State {}
        }
        """
        #expect(lint(source: src, path: featurePath, rules: [VMStateContractRule()]).isEmpty)
    }

    // MARK: - ③ dependency-direction (error)

    @Test("③ Domain이 Data를 의존하면 error")
    func depDirectionCatchesDomainToData() {
        let src = """
        let project = Project.createDomainModule(
            name: "SampleDomain",
            targets: [.sources],
            internalDependencies: [.module(.domain(.base)), .module(.data(.novel))]
        )
        """
        let vs = lint(source: src, path: domainManifest, rules: [DependencyDirectionRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "dependency-direction")
        #expect(vs.first?.severity == .error)
    }

    @Test("③ ui→domain은 허용된다")
    func depDirectionAllowsUIToDomain() {
        let src = """
        let project = Project.createUIModule(
            name: "SampleUI",
            targets: [.sources],
            internalDependencies: [.module(.domain(.base)), .module(.ui(.designSystem))]
        )
        """
        #expect(lint(source: src, path: "/Projects/UI/SampleUI/Project.swift", rules: [DependencyDirectionRule()]).isEmpty)
    }

    // MARK: - ⑤ service-no-branch (warning)

    @Test("⑤ Service의 if/switch는 warning으로 잡고 guard는 제외한다")
    func serviceBranchCatchesIfSwitchNotGuard() {
        let src = """
        struct DefaultSampleService {
            func f(_ x: Int) -> Int {
                guard x > 0 else { return 0 }
                if x > 1 { return 1 }
                switch x { default: return 2 }
            }
        }
        """
        let vs = lint(source: src, path: servicePath, rules: [ServiceBranchRule()])
        #expect(vs.count == 2) // if + switch (guard 제외)
        #expect(vs.allSatisfy { $0.ruleID == "service-no-branch" && $0.severity == .warning })
    }

    @Test("⑤ 삼항(?:)도 warning으로 잡는다")
    func serviceBranchCatchesTernary() {
        let src = """
        struct DefaultSampleService {
            func f(_ x: Int) -> Int? { x > 0 ? 1 : nil }
        }
        """
        #expect(lint(source: src, path: servicePath, rules: [ServiceBranchRule()]).count == 1)
    }

    // MARK: - ⑦ service-no-query-build (warning)

    @Test("⑦ Service의 XxxQuery() 생성은 warning, client.request·파라미터 타입은 제외")
    func serviceQueryBuildCatchesConstructionOnly() {
        let src = """
        struct DefaultSampleService {
            func f(_ q: FooQuery) async throws {
                _ = FooQuery(a: 1)
                _ = try await client.request(Endpoint.foo(q))
            }
        }
        """
        let vs = lint(source: src, path: servicePath, rules: [ServiceNoQueryBuildRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "service-no-query-build")
        #expect(vs.first?.severity == .warning)
    }

    // MARK: - ⑧ vm-naming-reverse (error)

    @Test("⑧ @Observable인데 이름이 *ViewModel이 아니면 error")
    func vmNamingReverseCatchesMisnamed() {
        let src = """
        import Observation
        @Observable
        final class SampleStore { private(set) var state = 0 }
        """
        let vs = lint(source: src, path: featurePath, rules: [VMNamingReverseRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "vm-naming-reverse")
        #expect(vs.first?.severity == .error)
    }

    @Test("⑧ @Observable *ViewModel과 @Observable 없는 클래스는 통과")
    func vmNamingReversePasses() {
        let src = """
        @Observable
        final class SampleViewModel { private(set) var state = 0 }
        final class SampleHelper {}
        """
        #expect(lint(source: src, path: featurePath, rules: [VMNamingReverseRule()]).isEmpty)
    }

    // MARK: - ⑨/⑩ protocol-naming (error) — protocol만 검사, co-locate 타입은 무시

    @Test("⑨ UseCase 폴더의 protocol이 *UseCase가 아니면 error, 곁 타입은 무시")
    func usecaseNamingChecksProtocolsOnly() {
        let rule = ProtocolNamingRule(
            id: "usecase-naming", layerPathFragment: "/Projects/Domain/",
            folderName: "UseCase", requiredSuffix: "UseCase"
        )
        let path = "/Projects/Domain/SampleDomain/Sources/UseCase/LoadSample.swift"
        let src = """
        public protocol LoadSample {}   // 위반: UseCase로 안 끝남
        public struct SampleData {}     // protocol 아님 → 무시(HomeData 같은 반환 Entity)
        """
        let vs = lint(source: src, path: path, rules: [rule])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "usecase-naming")
        #expect(vs.first?.severity == .error)
    }

    @Test("⑨ *UseCase protocol과 그 Default 구현은 통과")
    func usecaseNamingPasses() {
        let rule = ProtocolNamingRule(
            id: "usecase-naming", layerPathFragment: "/Projects/Domain/",
            folderName: "UseCase", requiredSuffix: "UseCase"
        )
        let path = "/Projects/Domain/SampleDomain/Sources/UseCase/LoadSampleUseCase.swift"
        let src = """
        public protocol LoadSampleUseCase {}
        public final class DefaultLoadSampleUseCase: LoadSampleUseCase {}
        """
        #expect(lint(source: src, path: path, rules: [rule]).isEmpty)
    }

    @Test("⑩ Repository 폴더의 protocol이 *Repository가 아니면 error, 곁 enum은 무시")
    func repositoryNamingChecksProtocolsOnly() {
        let rule = ProtocolNamingRule(
            id: "repository-naming", layerPathFragment: "/Projects/Domain/",
            folderName: "Repository", requiredSuffix: "Repository"
        )
        let path = "/Projects/Domain/SampleDomain/Sources/Repository/SampleStore.swift"
        let src = """
        public protocol SampleStore {}          // 위반
        public enum SampleError: Error {}       // protocol 아님 → 무시(AuthError·ProfileTarget 류)
        """
        let vs = lint(source: src, path: path, rules: [rule])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "repository-naming")
        #expect(vs.first?.severity == .error)
    }

    @Test("⑨/⑩ 중첩·기능그룹 폴더와 소문자 Usecase도 스코프에 든다(평평한 폴더만 보지 않는다)")
    func protocolNamingCoversNestedAndLowercaseFolders() {
        let ucRule = ProtocolNamingRule(
            id: "usecase-naming", layerPathFragment: "/Projects/Domain/",
            folderName: "UseCase", requiredSuffix: "UseCase"
        )
        // 기능그룹 하위 폴더의 오명명 protocol → 잡아야 한다(예: SettingDomain/AppUpdate/UseCase).
        let nested = "/Projects/Domain/SettingDomain/Sources/AppUpdate/UseCase/CheckUpdate.swift"
        #expect(lint(source: "public protocol CheckUpdate {}", path: nested, rules: [ucRule]).count == 1)
        // 소문자 `Usecase/` 폴더도 스코프(RecommendationDomain·BaseDomain).
        let lower = "/Projects/Domain/RecommendationDomain/Sources/Usecase/LoadHome.swift"
        #expect(lint(source: "public protocol LoadHome {}", path: lower, rules: [ucRule]).count == 1)
        // 올바른 이름은 통과.
        #expect(lint(source: "public protocol CheckUpdateUseCase {}", path: nested, rules: [ucRule]).isEmpty)

        let repoRule = ProtocolNamingRule(
            id: "repository-naming", layerPathFragment: "/Projects/Domain/",
            folderName: "Repository", requiredSuffix: "Repository"
        )
        let nestedRepo = "/Projects/Domain/NotificationDomain/Sources/Push/Repository/PushSetting.swift"
        #expect(lint(source: "public protocol PushSetting {}", path: nestedRepo, rules: [repoRule]).count == 1)
    }

    // MARK: - ⑪ factory-existence (module rule, error)

    @Test("⑪ public *DataFactory가 있으면 통과")
    func factoryExistencePasses() {
        let sources = [
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "public enum SampleDataFactory {}"),
            (path: "/Projects/Data/SampleData/Sources/Repository/DefaultSampleRepository.swift",
             source: "struct DefaultSampleRepository {}")
        ]
        #expect(lintModule(sources: sources, moduleName: "SampleData", rule: FactoryExistenceRule()).isEmpty)
    }

    @Test("⑪ public *DataFactory가 없으면 error (internal factory는 존재 인정 안 됨)")
    func factoryExistenceCatchesMissing() {
        let sources = [
            (path: "/Projects/Data/SampleData/Sources/Repository/DefaultSampleRepository.swift",
             source: "struct DefaultSampleRepository {}"),
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "enum SampleDataFactory {}")   // public 아님
        ]
        let vs = lintModule(sources: sources, moduleName: "SampleData", rule: FactoryExistenceRule())
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "factory-existence")
        #expect(vs.first?.severity == .error)
    }

    @Test("⑪ BaseData와 비-Data 모듈은 Factory 없어도 통과(스코프 밖)")
    func factoryExistenceSkipsBaseAndNonData() {
        let baseSources = [(
            path: "/Projects/Data/BaseData/Sources/Storage/AppStorage.swift",
            source: "public struct AppStorage {}"
        )]
        #expect(lintModule(sources: baseSources, moduleName: "BaseData", rule: FactoryExistenceRule()).isEmpty)

        let domainSources = [(
            path: "/Projects/Domain/SampleDomain/Sources/UseCase/SampleUseCase.swift",
            source: "public protocol SampleUseCase {}"
        )]
        #expect(lintModule(sources: domainSources, moduleName: "SampleDomain", rule: FactoryExistenceRule()).isEmpty)
    }

    // MARK: - ⑫ factory-exclusivity (module rule, error)

    @Test("⑫ Factory만 public이고 나머지가 internal이면 통과")
    func factoryExclusivityPasses() {
        let sources = [
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "public enum SampleDataFactory {}"),
            (path: "/Projects/Data/SampleData/Sources/Repository/DefaultSampleRepository.swift",
             source: "struct DefaultSampleRepository {}"),
            (path: "/Projects/Data/SampleData/Sources/DTO/SampleResponse.swift",
             source: "struct SampleResponse: Decodable {}")
        ]
        #expect(lintModule(sources: sources, moduleName: "SampleData", rule: FactoryExclusivityRule()).isEmpty)
    }

    @Test("⑫ Factory 외 public 타입이 있으면 error (타입별로 1건씩)")
    func factoryExclusivityCatchesPublicTypes() {
        let sources = [
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "public enum SampleDataFactory {}"),
            (path: "/Projects/Data/SampleData/Sources/Repository/DefaultSampleRepository.swift",
             source: "public struct DefaultSampleRepository {}"),   // 위반
            (path: "/Projects/Data/SampleData/Sources/DTO/SampleResponse.swift",
             source: "public struct SampleResponse: Decodable {}")  // 위반
        ]
        let vs = lintModule(sources: sources, moduleName: "SampleData", rule: FactoryExclusivityRule())
        #expect(vs.count == 2)
        #expect(vs.allSatisfy { $0.ruleID == "factory-exclusivity" && $0.severity == .error })
    }

    @Test("⑫ top-level public func/extension도 위반, 타입 내부 멤버 public은 허용")
    func factoryExclusivityCatchesNonTypeAndAllowsMembers() {
        // 타입 내부 멤버의 public은 바깥 타입이 internal이면 무해 → 통과.
        let memberSources = [(
            path: "/Projects/Data/SampleData/Sources/DTO/SampleResponse.swift",
            source: "struct SampleResponse { public let id: Int }"
        )]
        #expect(lintModule(sources: memberSources, moduleName: "SampleData", rule: FactoryExclusivityRule()).isEmpty)

        // 최상위 public func·extension은 위반.
        let topLevelSources = [(
            path: "/Projects/Data/SampleData/Sources/Support/Helpers.swift",
            source: """
            public func makeSomething() {}
            public extension String {}
            """
        )]
        #expect(lintModule(sources: topLevelSources, moduleName: "SampleData", rule: FactoryExclusivityRule()).count == 2)
    }

    @Test("⑫ BaseData와 비-Data 모듈은 스코프 밖(통과)")
    func factoryExclusivitySkipsBaseAndNonData() {
        let baseSources = [(
            path: "/Projects/Data/BaseData/Sources/Storage/AppStorage.swift",
            source: "public struct AppStorage {}"
        )]
        #expect(lintModule(sources: baseSources, moduleName: "BaseData", rule: FactoryExclusivityRule()).isEmpty)

        let domainSources = [(
            path: "/Projects/Domain/SampleDomain/Sources/UseCase/SampleUseCase.swift",
            source: "public protocol SampleUseCase {}"
        )]
        #expect(lintModule(sources: domainSources, moduleName: "SampleDomain", rule: FactoryExclusivityRule()).isEmpty)
    }

    // MARK: - ⑬ feature-exclusivity (module rule, error)

    @Test("⑬ Factory만 public이고 View/VM이 internal이면 통과")
    func featureExclusivityPasses() {
        let sources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/SampleView.swift",
             source: "struct SampleView {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/SampleViewModel.swift",
             source: "final class SampleViewModel {}")
        ]
        #expect(lintModule(sources: sources, moduleName: "SampleFeature", rule: FeatureExclusivityRule()).isEmpty)
    }

    @Test("⑬ Factory 외 public View/VM이 있으면 error (선언별 1건씩)")
    func featureExclusivityCatchesPublicViewAndVM() {
        let sources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/SampleView.swift",
             source: "public struct SampleView {}"),        // 위반
            (path: "/Projects/Feature/SampleFeature/Sources/SampleViewModel.swift",
             source: "public final class SampleViewModel {}")  // 위반
        ]
        let vs = lintModule(sources: sources, moduleName: "SampleFeature", rule: FeatureExclusivityRule())
        #expect(vs.count == 2)
        #expect(vs.allSatisfy { $0.ruleID == "feature-exclusivity" && $0.severity == .error })
    }

    @Test("⑬ Navigation/ 폴더의 public 조립 seam은 허용")
    func featureExclusivityAllowsNavigationSeam() {
        let sources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/Navigation/TabContentBuilder.swift",
             source: "public typealias TabContentBuilder = () -> Void")   // seam — 허용
        ]
        #expect(lintModule(sources: sources, moduleName: "SampleFeature", rule: FeatureExclusivityRule()).isEmpty)
    }

    @Test("⑬ 비-Feature 모듈은 스코프 밖(통과)")
    func featureExclusivitySkipsNonFeature() {
        let dataSources = [(
            path: "/Projects/Data/SampleData/Sources/DTO/SampleResponse.swift",
            source: "public struct SampleResponse {}"
        )]
        #expect(lintModule(sources: dataSources, moduleName: "SampleData", rule: FeatureExclusivityRule()).isEmpty)
    }

    // MARK: - ⑫/⑬ extension 노출·Navigation 좁힘 (Codex 리뷰 반영)

    @Test("⑫ 로컬 internal 타입 확장의 public 멤버는 허용, 외부 타입 확장의 public 멤버는 위반")
    func factoryExclusivityExtensionMembers() {
        // 로컬 internal 타입(SampleMapper) 확장 — 멤버 public이어도 대상이 internal이라 모듈 밖으로 안 샘 → 통과.
        let localExt = [
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "public enum SampleDataFactory {}"),
            (path: "/Projects/Data/SampleData/Sources/Mapper/SampleMapper.swift",
             source: "enum SampleMapper {}"),
            (path: "/Projects/Data/SampleData/Sources/Mapper/SampleMapper+X.swift",
             source: "extension SampleMapper { public static func f() {} }")
        ]
        #expect(lintModule(sources: localExt, moduleName: "SampleData", rule: FactoryExclusivityRule()).isEmpty)

        // 외부(도메인) public 타입 확장에 public 멤버 → 모듈 밖으로 API 노출 → 위반.
        let externalExt = [
            (path: "/Projects/Data/SampleData/Sources/Factory/SampleDataFactory.swift",
             source: "public enum SampleDataFactory {}"),
            (path: "/Projects/Data/SampleData/Sources/Support/Novel+X.swift",
             source: "extension Novel { public func leak() {} }")   // Novel은 로컬 타입 아님 → 위반
        ]
        let vs = lintModule(sources: externalExt, moduleName: "SampleData", rule: FactoryExclusivityRule())
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "factory-exclusivity" && vs.first?.severity == .error)
    }

    @Test("⑬ Navigation/의 구체 View는 seam이 아니라 위반(계약 typealias/protocol/Route enum만 허용)")
    func featureExclusivityNavigationOnlyAllowsContracts() {
        let sources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/Navigation/DebugView.swift",
             source: "public struct DebugView {}")   // Navigation이라도 구체 타입 → 위반
        ]
        let vs = lintModule(sources: sources, moduleName: "SampleFeature", rule: FeatureExclusivityRule())
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "feature-exclusivity" && vs.first?.severity == .error)
    }

    @Test("⑬ Navigation/의 public *Route enum은 라우트 계약 seam으로 허용(#253) — Route 아닌 enum·Navigation 밖 Route는 위반")
    func featureExclusivityAllowsRouteEnumInNavigation() {
        // Navigation/의 *Route enum — 화면 전환 의도 계약 → 허용.
        let routeSources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/Navigation/SampleRoute.swift",
             source: "public enum SampleRoute { case detail(Int) }")
        ]
        #expect(lintModule(sources: routeSources, moduleName: "SampleFeature", rule: FeatureExclusivityRule()).isEmpty)

        // Navigation/이라도 Route 접미사가 아닌 enum(상태 enum 등)은 여전히 위반.
        let stateEnumSources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/Navigation/SampleState.swift",
             source: "public enum SampleState { case loading }")   // Route 계약 아님 → 위반
        ]
        let stateVs = lintModule(sources: stateEnumSources, moduleName: "SampleFeature", rule: FeatureExclusivityRule())
        #expect(stateVs.count == 1)

        // Navigation/ 밖의 public *Route enum은 seam 자리가 아니므로 위반(폴더 규약 유지).
        let outsideSources = [
            (path: "/Projects/Feature/SampleFeature/Sources/Factory/SampleFeatureFactory.swift",
             source: "public enum SampleFeatureFactory {}"),
            (path: "/Projects/Feature/SampleFeature/Sources/SampleRoute.swift",
             source: "public enum SampleRoute { case detail(Int) }")   // 위치 위반
        ]
        let outsideVs = lintModule(sources: outsideSources, moduleName: "SampleFeature", rule: FeatureExclusivityRule())
        #expect(outsideVs.count == 1)
    }

    // MARK: - ⑭ feature-route-callback (warning)

    @Test("⑭ public 함수의 onXxxTapped/onXxxSelected 클로저 파라미터를 warning으로 잡는다")
    func routeCallbackCatchesNavigationClosures() {
        let src = """
        public enum SampleFeatureFactory {
            public static func makeView(
                onNovelTapped: @escaping (Int) -> Void,
                onFeedSelected: ((Int) -> Void)? = nil
            ) -> Int { 0 }
        }
        """
        let vs = lint(source: src, path: featurePath, rules: [FeatureRouteCallbackRule()])
        #expect(vs.count == 2)
        #expect(vs.allSatisfy { $0.ruleID == "feature-route-callback" && $0.severity == .warning })
    }

    @Test("⑭ onRoute·비-라우팅 콜백(onSubmitted 등)·internal 함수·클로저 아닌 파라미터는 오탐하지 않는다")
    func routeCallbackIgnoresLegitimateShapes() {
        let src = """
        public enum SampleFeatureFactory {
            public static func makeView(
                onRoute: @escaping (Int) -> Void,
                onAuthenticationRequired: @escaping () -> Void,
                onSubmitted: @escaping () -> Void,
                onNovelTapped: Bool,
                isNovelTapped: Bool,
                lastTapped: String
            ) -> Int { 0 }
        }
        struct SampleView {
            // internal 서브뷰의 로컬 콜백은 모듈 경계가 아니다 → 대상 아님.
            func row(onNovelTapped: @escaping (Int) -> Void) -> Int { 0 }
        }
        """
        #expect(lint(source: src, path: featurePath, rules: [FeatureRouteCallbackRule()]).isEmpty)
    }

    @Test("⑭ 비-Feature 경로(App/Data)는 스코프 밖")
    func routeCallbackSkipsNonFeature() {
        let src = "public func makeView(onNovelTapped: @escaping (Int) -> Void) -> Int { 0 }"
        let appPath = "/Projects/App/Sources/Home/HomeRootView.swift"
        #expect(lint(source: src, path: appPath, rules: [FeatureRouteCallbackRule()]).isEmpty)
    }

    @Test("⑭ public extension 안의 함수는 modifier가 없어도 실질 public — 잡는다(안의 private은 제외)")
    func routeCallbackCatchesPublicExtensionMembers() {
        let src = """
        public extension SampleFeatureFactory {
            static func makeView(onNovelTapped: @escaping (Int) -> Void) -> Int { 0 }
            private static func helper(onFeedTapped: @escaping (Int) -> Void) -> Int { 0 }
        }
        extension SampleFeatureFactory {
            static func internalMake(onNovelTapped: @escaping (Int) -> Void) -> Int { 0 }
        }
        """
        let vs = lint(source: src, path: featurePath, rules: [FeatureRouteCallbackRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "feature-route-callback")
    }

    // MARK: - ⑮ repository-error-frozen (error)

    private static let repositoryErrorPath = "/Projects/Domain/BaseDomain/Sources/RepositoryError.swift"

    /// 허용 목록 그대로(+추가 케이스)로 `enum RepositoryError` 소스를 만든다 — 목록이 바뀌어도 테스트는 그대로.
    private func repositoryErrorSource(removing removed: String? = nil, adding added: [String] = []) -> String {
        let cases = RepositoryErrorFrozenRule.allowedCases.sorted().filter { $0 != removed } + added
        return "public enum RepositoryError: Error {\n"
            + cases.map { "    case \($0)" }.joined(separator: "\n")
            + "\n}"
    }

    @Test("⑮ RepositoryError 케이스가 허용 목록과 같으면 통과")
    func repositoryErrorFrozenPassesAllowedCases() {
        let vs = lint(source: repositoryErrorSource(), path: Self.repositoryErrorPath, rules: [RepositoryErrorFrozenRule()])
        #expect(vs.isEmpty)
    }

    @Test("⑮ 허용 목록에 없는 케이스를 추가하면 error — 기능 에러로 옮기라고 안내")
    func repositoryErrorFrozenCatchesAddedCase() {
        let src = repositoryErrorSource(adding: ["duplicateNickname"])
        let vs = lint(source: src, path: Self.repositoryErrorPath, rules: [RepositoryErrorFrozenRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.ruleID == "repository-error-frozen")
        #expect(vs.first?.severity == .error)
        #expect(vs.first?.message.contains("duplicateNickname") == true)
        #expect(vs.first?.message.contains("SubmitFeedError") == true)
    }

    @Test("⑮ 허용 목록의 케이스를 빼도 error")
    func repositoryErrorFrozenCatchesRemovedCase() {
        let src = repositoryErrorSource(removing: "forbidden")
        let vs = lint(source: src, path: Self.repositoryErrorPath, rules: [RepositoryErrorFrozenRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.message.contains("forbidden") == true)
    }

    @Test("⑮ 케이스 이름을 바꾸면 빠진 쪽과 새로 생긴 쪽을 각각 error로 잡는다")
    func repositoryErrorFrozenCatchesRenamedCase() {
        let src = repositoryErrorSource(removing: "notFound", adding: ["missing"])
        let vs = lint(source: src, path: Self.repositoryErrorPath, rules: [RepositoryErrorFrozenRule()])
        #expect(vs.count == 2)
        #expect(vs.contains { $0.message.contains("notFound") })
        #expect(vs.contains { $0.message.contains("missing") })
    }

    @Test("⑮ 연관값 케이스·한 줄 여러 케이스도 이름으로 비교한다")
    func repositoryErrorFrozenComparesCaseNames() {
        let src = """
        public enum RepositoryError: Error {
            case networkUnavailable, authenticationRequired
            case serverUnavailable, invalidData, notFound, forbidden, unknown
            case rateLimited(retryAfter: Int)
        }
        """
        let vs = lint(source: src, path: Self.repositoryErrorPath, rules: [RepositoryErrorFrozenRule()])
        #expect(vs.count == 1)
        #expect(vs.first?.message.contains("rateLimited") == true)
    }

    @Test("⑮ 다른 Domain 파일로 옮겨도 검사하고, 다른 이름의 enum·Domain 밖은 대상이 아니다")
    func repositoryErrorFrozenScope() {
        let added = repositoryErrorSource(adding: ["privateNovel"])
        let movedPath = "/Projects/Domain/FeedDomain/Sources/Error/RepositoryError.swift"
        #expect(lint(source: added, path: movedPath, rules: [RepositoryErrorFrozenRule()]).count == 1)

        let featureError = "public enum SubmitFeedError: Error { case unavailableCollection }"
        #expect(lint(source: featureError, path: movedPath, rules: [RepositoryErrorFrozenRule()]).isEmpty)

        let dataPath = "/Projects/Data/FeedData/Sources/RepositoryError.swift"
        #expect(lint(source: added, path: dataPath, rules: [RepositoryErrorFrozenRule()]).isEmpty)
    }
}
