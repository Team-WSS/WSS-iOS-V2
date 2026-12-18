import Foundation
import SwiftSyntax

/// 규칙⑮ 공용 에러 고정 — 하드 게이트(error).
/// 공용 `RepositoryError`(BaseDomain)의 케이스 목록이 허용 목록(`allowedCases`)과 정확히 같아야 한다.
/// 케이스를 **추가**해도, **빼도** 위반이다.
///
/// **왜**: 공용 에러에 "기능 하나에만 있는 실패 이유"(예: 비공개 프로필·중복 신고)가 쌓이면 모든 화면이
/// 남의 사정을 알아야 하고, 공용 처리(세션 만료·네트워크 안내)의 경계도 흐려진다. 문서 규칙만으로는 사람도
/// AI도 다시 추가하므로(#321) CI로 막는다. 기능 전용 실패는 그 기능 도메인에 전용 에러를 만든다
/// (`SubmitFeedError`·`AuthError` 모양 — 기능 케이스 + `.repository(RepositoryError)`).
///
/// **허용 목록을 코드 상수로 두는 이유**: 정말 모든 저장소에 공통인 실패가 생기면 이 목록을 고쳐야 하므로,
/// 그 변경이 PR diff에 그대로 드러나 리뷰에서 바로 판단된다.
///
/// **스코프**: `Projects/Domain/**/Sources`에서 `enum RepositoryError`를 선언한 파일 전부 — 정본 위치
/// (`BaseDomain/Sources/RepositoryError.swift`)에서 옮겨도 계속 검사된다. 케이스 이름만 비교한다(연관값 무관).
struct RepositoryErrorFrozenRule: Rule {
    let id = "repository-error-frozen"
    let severity: Severity = .error

    /// 모든 저장소에 공통인 실패만. 순서는 의미 없다(집합 비교).
    static let allowedCases: Set<String> = [
        "networkUnavailable",
        "authenticationRequired",
        "serverUnavailable",
        "invalidData",
        "notFound",
        "forbidden",
        "unknown",
        // ⚠️ #321 이관 중 임시 허용 — 각 기능 에러로 옮긴 뒤 이 두 줄을 지운다.
        "privateProfile",
        "alreadyReported",
    ]

    static let guidance = "기능 전용 실패 이유는 그 기능 도메인에 전용 에러 타입을 만들 것 (예: `SubmitFeedError`, `AuthError`)"

    func applies(to path: String) -> Bool {
        path.hasSuffix(".swift") && path.contains("/Projects/Domain/") && path.contains("/Sources/")
    }

    func check(_ tree: SourceFileSyntax, path: String, converter: SourceLocationConverter) -> [Violation] {
        let visitor = RepositoryErrorFrozenVisitor(
            ruleID: id, severity: severity, path: path, converter: converter
        )
        visitor.walk(tree)
        return visitor.violations
    }
}

private final class RepositoryErrorFrozenVisitor: SyntaxVisitor {
    private(set) var violations: [Violation] = []
    private let ruleID: String
    private let severity: Severity
    private let path: String
    private let converter: SourceLocationConverter

    init(ruleID: String, severity: Severity, path: String, converter: SourceLocationConverter) {
        self.ruleID = ruleID
        self.severity = severity
        self.path = path
        self.converter = converter
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
        guard node.name.text == "RepositoryError" else { return .visitChildren }

        let allowed = RepositoryErrorFrozenRule.allowedCases
        var declared: Set<String> = []
        for member in node.memberBlock.members {
            guard let caseDecl = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
            for element in caseDecl.elements {
                let name = element.name.text
                declared.insert(name)
                if !allowed.contains(name) {
                    record(element, "RepositoryError에 허용되지 않은 케이스 '\(name)' — \(RepositoryErrorFrozenRule.guidance). "
                        + "모든 저장소에 공통인 실패라면 RepositoryErrorFrozenRule.allowedCases를 고친다")
                }
            }
        }

        let missing = allowed.subtracting(declared).sorted()
        if !missing.isEmpty {
            record(node, "RepositoryError에서 허용 목록의 케이스가 빠짐: \(missing.joined(separator: ", ")) — "
                + "공용 케이스를 지웠다면 RepositoryErrorFrozenRule.allowedCases도 함께 고친다")
        }
        return .skipChildren
    }

    private func record(_ node: some SyntaxProtocol, _ message: String) {
        let line = node.startLocation(converter: converter, afterLeadingTrivia: true).line
        violations.append(Violation(path: path, line: line, ruleID: ruleID, message: message, severity: severity))
    }
}
