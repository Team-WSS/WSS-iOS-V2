import SwiftUI
import DesignSystem

public struct WSSCTAButton: View {

    /// 버튼 글자 크기. 버튼 높이·모양은 같고 글자만 다르다.
    public enum TitleSize {
        /// `title1` — 화면 전체의 주 행동(온보딩 "완료", "웹소소 시작하기" 등).
        case large
        /// `title2` — 시트·필터 하단의 확정 버튼("작품 찾기", "해당 작품 연결" 등). 옆의 "초기화"(`WSSResetButton`)와 같은 크기다.
        case medium

        var fontStyle: WSSFontStyle {
            switch self {
            case .large: .title1
            case .medium: .title2
            }
        }
    }

    let title: String
    let titleSize: TitleSize
    let isEnabled: Bool
    let action: () -> Void

    public init(
        title: String,
        titleSize: TitleSize = .large,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.titleSize = titleSize
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .applyWSSFont(titleSize.fontStyle)
                .foregroundStyle(Color.wssWhite)
                .frame(maxWidth: .infinity)
                .frame(height: 53)
        }
        .background(isEnabled ? Color.wssPrimary100 : Color.wssGray70)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .disabled(!isEnabled)
    }
}

#Preview {
    VStack(spacing: 16) {
        WSSCTAButton(title: "웹소소 시작하기") { print("Tap!")}
        WSSCTAButton(title: "해당하는 글 보기", titleSize: .medium) { print("Tap!")}
        WSSCTAButton(title: "비활성 상태", isEnabled: false) { }
    }
    .padding(.horizontal, 16)
}
