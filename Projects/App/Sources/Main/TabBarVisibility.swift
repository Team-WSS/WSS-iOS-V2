//
//  TabBarVisibility.swift
//  WSS-iOS
//
//  Copyright © 2026 kr.websoso.app. All rights reserved.
//

import SwiftUI
import UIKit

extension View {
    /// 탭에서 push된 화면이 하단 탭바를 가릴 때 쓴다.
    ///
    /// ⚠️ `.toolbar(.hidden, for: .tabBar)`를 **pop 시 파괴되는 destination 뷰**(각 Root의
    /// `.navigationDestination` 클로저 안)에 붙이면, root 복귀 시 destination이 스택에서 빠진
    /// **뒤에야** SwiftUI가 탭바 복원을 별도 단계로 처리해 탭바가 뒤늦게 붙는다 — 홈이 "탭바 없이"
    /// 먼저 그려졌다가 ~수백 ms 뒤 탭바가 올라오며 콘텐츠가 튀는 게 실측됐다(iOS 26 Liquid Glass에서
    /// 더 두드러짐). 그래서 숨김 여부를 **항상 살아 있는 `NavigationStack` 컨테이너**에 걸어
    /// (`hidden`은 `path.isEmpty`로 판단), modifier 호스트가 파괴되지 않고 **값만** 바뀌게 한다 —
    /// 탭바 복원이 뷰 teardown이 아니라 값 변화로 처리돼 pop과 더 잘 동기화된다.
    ///
    /// 각 탭 Root는 `.navigationDestination` 클로저 안이 아니라 `NavigationStack { … }` 호출부에
    /// `.hidesTabBar(when: !path.isEmpty)`로 건다. 새 탭 Root를 추가할 때도 이 자리에 붙일 것.
    func hidesTabBar(when hidden: Bool) -> some View {
        toolbar(hidden ? .hidden : .visible, for: .tabBar)
    }

    /// iOS 26에서 '투명도 줄이기'를 켜면 숨긴 탭바의 배경과 하단 safe area가 남아 화면 아래를 가린다(FB22913365).
    /// push된 화면이 붙거나 갱신될 때마다 UIKit으로 숨김을 다시 걸어 바로잡는다. 다시 보이는 건 `hidesTabBar(when:)`가 맡는다.
    func reassertsHiddenTabBar() -> some View {
        background(HiddenTabBarReasserter())
    }
}

private struct HiddenTabBarReasserter: UIViewControllerRepresentable {

    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.reassert()
    }

    static func dismantleUIViewController(_ uiViewController: Controller, coordinator: ()) {
        uiViewController.isDismantled = true
    }

    final class Controller: UIViewController {

        fileprivate var isDismantled = false

        override func loadView() {
            let view = UIView()
            view.isUserInteractionEnabled = false
            self.view = view
        }

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            reassert()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            reassert()
        }

        func reassert() {
            guard #available(iOS 26.0, *) else { return }
            if #available(iOS 27.0, *) { return }
            guard UIAccessibility.isReduceTransparencyEnabled,
                  !isDismantled,
                  parent != nil,
                  !isLeavingNavigationStack,
                  let tabBarController = resolvedTabBarController else { return }
            tabBarController.setTabBarHidden(true, animated: false)
        }

        private var isLeavingNavigationStack: Bool {
            var page: UIViewController = self
            while let parent = page.parent, !(parent is UINavigationController) {
                page = parent
            }
            guard let navigationController = page.parent as? UINavigationController else { return false }
            return page.isMovingFromParent
                || navigationController.viewControllers.count <= 1
                || !navigationController.viewControllers.contains(page)
        }

        private var resolvedTabBarController: UITabBarController? {
            if let tabBarController {
                return tabBarController
            }
            var responder: UIResponder? = viewIfLoaded
            while let current = responder {
                if let tabBarController = current as? UITabBarController {
                    return tabBarController
                }
                responder = current.next
            }
            return nil
        }
    }
}
