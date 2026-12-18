import Foundation
import SwiftParser
import SwiftSyntax

/// 등록된 파일 단위 규칙 전체. 새 규칙은 여기 추가한다.
let allRules: [Rule] = [
    VMContractRule(),
    VMStateContractRule(),
    DependencyDirectionRule(),
    ServiceBranchRule(),
    ServiceNoQueryBuildRule(),
    VMNamingReverseRule(),
    ProtocolNamingRule(
        id: "usecase-naming",
        layerPathFragment: "/Projects/Domain/",
        folderName: "UseCase",
        requiredSuffix: "UseCase"
    ),
    ProtocolNamingRule(
        id: "repository-naming",
        layerPathFragment: "/Projects/Domain/",
        folderName: "Repository",
        requiredSuffix: "Repository"
    ),
    FeatureRouteCallbackRule(),
    RepositoryErrorFrozenRule(),
    // #293 테스트 = 기능 명세 (TestSpecScope.modules에 든 모듈만)
    TestNamingRule(),
    TestAssertionRule(),
    TestNameNumberRule(),
    TestStructureRule(),
    TestActSizeRule(),
    TestBodyLengthRule(),
    TestArgumentsRule(),
    TestDeterminismRule(),
    TestResultOnlyRule(),
    TestDoubleQueryRule()
]

/// 등록된 모듈 단위 규칙 전체. 파일 하나가 아니라 모듈 전체를 봐야 하는 규칙(존재성 등)을 여기 둔다.
let allModuleRules: [ModuleRule] = [
    FactoryExistenceRule(),
    FactoryExclusivityRule(),
    FeatureExclusivityRule(),
    // #293 테스트 = 기능 명세 (TestSpecScope.modules에 든 모듈만)
    TestPassThroughRule(),
    TestRequiredRule(),
    TestErrorCaseRule(),
    TestSourceConstantRule()
]

/// 소스 문자열 하나에 규칙을 적용해 위반을 반환한다(테스트 진입점).
/// `path`는 스코프 판정(applies)과 리포트에 함께 쓰인다 → 테스트는 `/Projects/...` 형태로 준다.
func lint(source: String, path: String, rules: [Rule] = allRules) -> [Violation] {
    let tree = Parser.parse(source: source)
    let converter = SourceLocationConverter(fileName: path, tree: tree)
    var result: [Violation] = []
    for rule in rules where rule.applies(to: path) {
        result.append(contentsOf: rule.check(tree, path: path, converter: converter))
    }
    let lines = source.components(separatedBy: "\n")
    return AllowComment.filter(result) { $0 == path ? lines : nil }
}

/// 모듈 단위 규칙 테스트 진입점 — 여러 소스 문자열을 한 모듈로 묶어 규칙을 돌린다.
/// applies로 거른 뒤 파싱해 check에 넘긴다(드라이버 `runArchLint`의 모듈 패스와 동일 흐름).
func lintModule(sources: [(path: String, source: String)], moduleName: String, rule: ModuleRule) -> [Violation] {
    let files: [ParsedFile] = sources
        .filter { rule.applies(to: $0.path) }
        .map { ParsedFile(path: $0.path, tree: Parser.parse(source: $0.source)) }
    let lines = Dictionary(sources.map { ($0.path, $0.source.components(separatedBy: "\n")) }) { first, _ in first }
    return AllowComment.filter(rule.check(moduleName: moduleName, files: files)) { lines[$0] }
}

/// 테스트 목록 파일 테스트 진입점 — 소스 문자열들을 한 모듈의 테스트 파일로 보고 목록을 만든다.
func renderTestSpec(sources: [(path: String, source: String)], moduleName: String) -> String {
    let files = sources.map { ParsedFile(path: $0.path, tree: Parser.parse(source: $0.source)) }
    return TestSpecDocument.render(module: moduleName, files: files)
}

/// <repoRoot>/Projects 아래 모든 .swift 파일의 전체 경로.
func swiftFiles(under repoRoot: String) -> [String] {
    let projectsRoot = repoRoot + "/Projects"
    guard let enumerator = FileManager.default.enumerator(atPath: projectsRoot) else {
        FileHandle.standardError.write(Data("ArchLint: Projects 디렉토리를 찾지 못했습니다: \(projectsRoot)\n".utf8))
        return []
    }
    var files: [String] = []
    for case let relative as String in enumerator where relative.hasSuffix(".swift") {
        files.append(projectsRoot + "/" + relative)
    }
    return files.sorted()
}

/// 리포트·주석용 레포 루트 기준 경로(repoRoot 접두·선행 "./" 제거).
func repoRelative(_ path: String, repoRoot: String) -> String {
    var p = path
    let prefix = repoRoot + "/"
    if p.hasPrefix(prefix) { p.removeFirst(prefix.count) }
    if p.hasPrefix("./") { p.removeFirst(2) }
    return p
}

/// 전체 실행: <repoRoot>/Projects 스캔 → 규칙 적용 → 출력 → 종료코드(error>0 이면 1).
/// GitHub Actions 환경이면 ::error/::warning 주석도 emit 한다.
/// `writeTestSpecs`면 명세 모듈의 테스트 목록 파일을 새로 쓰고, 아니면 최신인지 검사한다.
public func runArchLint(repoRoot: String, isGitHubActions: Bool, debug: Bool, writeTestSpecs: Bool = false) -> Int32 {
    func debugLog(_ message: String) {
        guard debug else { return }
        FileHandle.standardError.write(Data(("DEBUG " + message + "\n").utf8))
    }

    var allViolations: [Violation] = []
    let scanned = swiftFiles(under: repoRoot)
    debugLog("scanned .swift files: \(scanned.count)")

    // 파일별 파싱 캐시 — 같은 파일을 파일 단위 규칙과 모듈 단위 규칙이 모두 필요로 할 때 한 번만 파싱한다.
    struct Parsed { let relPath: String; let tree: SourceFileSyntax; let converter: SourceLocationConverter }
    var parseCache: [String: Parsed] = [:]
    func parse(_ file: String) -> Parsed? {
        if let cached = parseCache[file] { return cached }
        guard let source = try? String(contentsOfFile: file, encoding: .utf8) else {
            debugLog("read failed -> \(file)")
            return nil
        }
        let tree = Parser.parse(source: source)
        let relPath = repoRelative(file, repoRoot: repoRoot)
        let parsed = Parsed(relPath: relPath, tree: tree, converter: SourceLocationConverter(fileName: relPath, tree: tree))
        parseCache[file] = parsed
        return parsed
    }

    // 1) 파일 단위 규칙.
    for file in scanned {
        // applies는 전체경로(Projects 앞에 슬래시가 있는)로 판정하고, 리포트는 레포 상대경로로.
        let applicable = allRules.filter { $0.applies(to: file) }
        guard !applicable.isEmpty else { continue }
        debugLog("applicable [\(applicable.map { $0.id }.joined(separator: ","))] -> \(file)")
        guard let p = parse(file) else { continue }
        for rule in applicable {
            allViolations.append(contentsOf: rule.check(p.tree, path: p.relPath, converter: p.converter))
        }
    }

    // 2) 모듈 단위 규칙 — Project.swift를 가진 정식 모듈만 대상(레지스트리 밖 유령 폴더는 자동 제외).
    if !allModuleRules.isEmpty {
        let moduleDirs = Set(scanned
            .filter { $0.hasSuffix("/Project.swift") }
            .map { String($0.dropLast("/Project.swift".count)) })
        debugLog("module dirs (with Project.swift): \(moduleDirs.count)")
        for dir in moduleDirs.sorted() {
            let moduleName = String(dir.split(separator: "/").last ?? "")
            for rule in allModuleRules {
                let files: [ParsedFile] = scanned
                    .filter { $0.hasPrefix(dir + "/") && rule.applies(to: $0) }
                    .compactMap { file -> ParsedFile? in
                        guard let p = parse(file) else { return nil }
                        return ParsedFile(path: p.relPath, tree: p.tree)
                    }
                allViolations.append(contentsOf: rule.check(moduleName: moduleName, files: files))
            }
        }
    }

    // 3) 테스트 목록 파일(TEST_SPEC.md) — 명세 모듈마다 테스트 이름으로 만든 파일이 최신인지.
    let specModuleDirs = scanned
        .filter { $0.hasSuffix("/Project.swift") }
        .map { String($0.dropLast("/Project.swift".count)) }
        .filter { TestSpecScope.modules.contains(String($0.split(separator: "/").last ?? "")) }
    for dir in specModuleDirs.sorted() {
        let moduleName = String(dir.split(separator: "/").last ?? "")
        let testFiles: [ParsedFile] = scanned
            .filter { $0.hasPrefix(dir + "/Tests/") }
            .compactMap { file in parse(file).map { ParsedFile(path: $0.relPath, tree: $0.tree) } }
        let rendered = TestSpecDocument.render(module: moduleName, files: testFiles)
        let specPath = dir + "/" + TestSpecDocument.fileName
        if writeTestSpecs {
            try? rendered.write(toFile: specPath, atomically: true, encoding: .utf8)
            print("갱신: \(repoRelative(specPath, repoRoot: repoRoot))")
        } else if (try? String(contentsOfFile: specPath, encoding: .utf8)) != rendered {
            allViolations.append(Violation(
                path: repoRelative(specPath, repoRoot: repoRoot), line: 1, ruleID: TestSpecDocument.ruleID,
                message: "테스트 목록 파일이 테스트와 다르다 — `swift run --package-path Tooling/ArchLint ArchLint --write-test-specs .`로 갱신해 커밋한다",
                severity: .error
            ))
        }
    }

    // `// archlint:allow <규칙> — 이유`로 사람이 승인한 예외를 뺀다.
    let linesByPath = Dictionary(parseCache.values.map { ($0.relPath, $0.tree.description.components(separatedBy: "\n")) }) { first, _ in first }
    allViolations = AllowComment.filter(allViolations) { linesByPath[$0] }

    allViolations.sort { ($0.path, $0.line) < ($1.path, $1.line) }
    for v in allViolations {
        print("\(v.severity.rawValue.uppercased()) \(v.path):\(v.line) [\(v.ruleID)] \(v.message)")
        if isGitHubActions {
            print("::\(v.severity.rawValue) file=\(v.path),line=\(v.line)::[\(v.ruleID)] \(v.message)")
        }
    }

    let errorCount = allViolations.filter { $0.severity == .error }.count
    let warningCount = allViolations.filter { $0.severity == .warning }.count
    print("ArchLint: error \(errorCount)건, warning \(warningCount)건")
    return errorCount > 0 ? 1 : 0
}
