// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2026 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import SwiftUI

extension View {

    /// For a view inside a `NavigationStack` presented by UIKit: drops the stack's own background, which a SwiftUI `.sheet` drops by itself.
    /// The hosting controller's `view.backgroundColor` must be `.clear` as well.
    public func showingSheetGlass() -> some View {
        modifier(SheetGlassBackground())
    }
}

private struct SheetGlassBackground: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.containerBackground(.clear, for: .navigation)
        } else {
            content
        }
    }
}
