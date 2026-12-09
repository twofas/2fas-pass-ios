// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2025 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import SwiftUI
import CommonUI

private struct Constants {
    static let strikethroughThickness: CGFloat = 1
}

struct OnboardingStepDimmedView: View {
    let title: LocalizedStringResource
    let subtitle: LocalizedStringResource
    let isSelected: Bool
    let isChecked: Bool
    let isTitleStrikethrough: Bool
    let areTextsGreyedOut: Bool
    
    init(title: LocalizedStringResource,
         subtitle: LocalizedStringResource,
         isSelected: Bool = false,
         isChecked: Bool = false,
         isTitleStrikethrough: Bool = false,
         areTextsGreyedOut: Bool = false) {
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.isChecked = isChecked
        self.isTitleStrikethrough = isTitleStrikethrough
        self.areTextsGreyedOut = areTextsGreyedOut
    }

    var body: some View {
        HStack(spacing: Spacing.s) {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(title)
                    .font(.calloutEmphasized)
                    .animatedStrikethrough(isActive: isChecked)
                    .foregroundStyle(.neutral950)
                    .animation(.linear(duration: 0.3), value: isChecked)
                
                Text(subtitle)
                    .foregroundStyle(.neutral500)
                    .font(.footnote)
            }
            .opacity(areTextsGreyedOut ? 0.5 : 1)
            
            Spacer(minLength: 0)
            
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .frame(width: 18, height: 18)
                .foregroundStyle(.brand500)
                .opacity(isChecked ? 1 : 0)
                .animation(.easeInOut(duration: 0.4).delay(0.2), value: isChecked)
        }
        .padding(Spacing.l)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .foregroundStyle(.neutral50)
                .opacity(areTextsGreyedOut ? 0.5 : 1)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(.brand300, lineWidth: isSelected ? 2 : 0)
                .opacity(areTextsGreyedOut ? 0.5 : 1)
                .animation(.easeInOut, value: isSelected)
        )
    }
}

private extension Text {

    /// Strikes every line through, one after another; before iOS 18 the lines appear without the drawing animation.
    @ViewBuilder
    func animatedStrikethrough(isActive: Bool) -> some View {
        if #available(iOS 18.0, *) {
            textRenderer(StrikethroughTextRenderer(progress: isActive ? 1 : 0))
        } else {
            strikethrough(isActive)
        }
    }
}

@available(iOS 18.0, *)
private struct StrikethroughTextRenderer: TextRenderer {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let totalWidth = layout.reduce(0) { $0 + $1.typographicBounds.width }
        var remainingWidth = totalWidth * progress

        for line in layout {
            context.draw(line)

            let lineRect = line.typographicBounds.rect
            let width = min(lineRect.width, remainingWidth)
            remainingWidth -= width
            guard width > 0 else { continue }

            let strike = CGRect(
                x: lineRect.minX,
                y: lineRect.midY - Constants.strikethroughThickness / 2,
                width: width,
                height: Constants.strikethroughThickness
            )
            context.fill(Path(strike), with: .foreground)
        }
    }
}

#Preview {
    OnboardingStepDimmedView(
        title: "Title",
        subtitle: "Subtitle",
        isSelected: true,
        isChecked: true,
        isTitleStrikethrough: true,
        areTextsGreyedOut: true
    )
    .padding(.horizontal, 16)
}
