// SPDX-License-Identifier: BUSL-1.1
//
// Copyright © 2025 Two Factor Authentication Service, Inc.
// Licensed under the Business Source License 1.1
// See LICENSE file for full terms

import UIKit
import SwiftUI
import Common

private struct Constants {
    static let wifiNetworkQRCodeScannerDetentIdentifier = UISheetPresentationController.Detent.Identifier("wifiNetworkQRCodeScanner")
    static let wifiNetworkQRCodeScannerMaxDetentValue: CGFloat = 500
}

protocol ItemEditorNavigationFlowControllerParent: AnyObject {
    func closeItemEditor(with result: SaveItemResult)
}

final class ItemEditorNavigationFlowController: NavigationFlowController {
    private weak var parent: ItemEditorNavigationFlowControllerParent?

    static func present(
        on viewController: UIViewController,
        parent: ItemEditorNavigationFlowControllerParent,
        editItemID: ItemID?,
        changeRequest: (any ItemDataChangeRequest)? = nil,
        sourceView: UIView? = nil
    ) {
        let flowController = ItemEditorNavigationFlowController()
        flowController.parent = parent

        let navi = CommonNavigationControllerFlow(flowController: flowController)

        flowController.navigationController = navi

        ItemEditorFlowController.setAsRoot(
            on: navi,
            parent: flowController,
            editItemID: editItemID,
            changeRequest: changeRequest
        )

        if #available(iOS 26.0, *), let sourceView {
            let options = UIViewController.Transition.ZoomOptions()
            options.interactiveDismissShouldBegin = { _ in false }
            navi.preferredTransition = .zoom(options: options, sourceViewProvider: { _ in sourceView })
        }
        
        // Window-trait-driven, not device-driven: a compact iPad multitasking window takes the
        // full-screen path designed for compact width, while iPhone behavior is unchanged
        // (regular×regular never holds there — Max landscape is compact-height).
        if viewController.isInRegularSizedWindow {
            navi.configureAsLargeModal()
        } else {
            navi.configureAsFullScreenModal()
        }

        viewController.present(navi, animated: true)
    }

    static func buildView(
        parent: ItemEditorNavigationFlowControllerParent,
        editItemID: ItemID?,
        changeRequest: (any ItemDataChangeRequest)?
    ) -> UIViewController {
        let flowController = ItemEditorNavigationFlowController()
        flowController.parent = parent

        let navi = CommonNavigationControllerFlow(flowController: flowController)

        flowController.navigationController = navi

        ItemEditorFlowController.setAsRoot(
            on: navi,
            parent: flowController,
            editItemID: editItemID,
            changeRequest: changeRequest,
        )

        return navi
    }
}

extension ItemEditorNavigationFlowController: ItemEditorFlowControllerParent {
    func closeItemEditor(with result: SaveItemResult) {
        // UIKit drops a dismiss issued while an alert over the editor is still disappearing.
        if let presentedTransition = navigationController.presentedViewController?.transitionCoordinator {
            presentedTransition.animate(alongsideTransition: nil) { [weak self] _ in
                self?.parent?.closeItemEditor(with: result)
            }
        } else {
            parent?.closeItemEditor(with: result)
        }
    }

    func itemEditorChangeProtectionLevel(
        current: ItemProtectionLevel,
        completion: @escaping (ItemProtectionLevel) -> Void
    ) {
        ChangeProtectionLevelFlowController.push(
            on: navigationController,
            parent: self,
            current: current,
            completion: completion
        )
    }

    func itemEditorToCustomizeIcon(
        data: CustomizeIconData,
        completion: @escaping (PasswordIconType) -> Void
    ) {
        CustomizeIconFlowController.push(
            on: navigationController,
            parent: self,
            data: data,
            completion: completion
        )
    }

    func itemEditorToSelectTags(
        selectedTags: [ItemTagData],
        onChange: @escaping ([ItemTagData]) -> Void
    ) {
        let selectTagsView = SelectTagsRouter.buildView(
            selectedTags: selectedTags,
            onChanged: onChange
        )

        let hostingController = UIHostingController(rootView: selectTagsView)
        hostingController.title = String(localized: .selectTagsTitle)
        navigationController.pushViewController(hostingController, animated: true)
    }

    func itemEditorToWiFiNetworkQRCodeScanner(onScanned: @escaping (WiFiQRCodeData) -> Void) {
        let scannerViewController = UIHostingController(
            rootView: WiFiNetworkQRCodeScannerRouter.buildView(onScanned: onScanned)
        )

        if let sheet = scannerViewController.sheetPresentationController, navigationController.isInRegularSizedWindow == false {
            sheet.detents = [
                .custom(identifier: Constants.wifiNetworkQRCodeScannerDetentIdentifier) { context in
                    min(context.maximumDetentValue, Constants.wifiNetworkQRCodeScannerMaxDetentValue)
                },
            ]
            sheet.selectedDetentIdentifier = Constants.wifiNetworkQRCodeScannerDetentIdentifier
            sheet.prefersGrabberVisible = true
        }

        navigationController.present(scannerViewController, animated: true)
    }

    func itemEditorItemChangedOnOtherDevice(deleted: Bool) {
        let title = String(localized: deleted ? .loginErrorDeletedOtherDevice : .loginErrorEditedOtherDevice)
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: String(localized: .commonClose), style: .cancel) { [weak self] _ in
            self?.closeItemEditor(with: .failure(.userCancelled))
        })
        let presenter = navigationController.presentedViewController ?? navigationController
        presenter?.present(alert, animated: true)
    }
}

extension ItemEditorNavigationFlowController: ChangeProtectionLevelFlowControllerParent {
    func closeProtectionLevel() {
        navigationController.popToRootViewController(animated: true)
    }
}

extension ItemEditorNavigationFlowController: CustomizeIconFlowControllerParent {
    func closeCustomizeIcon() {
        navigationController.popToRootViewController(animated: true)
    }
}
