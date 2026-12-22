/*
 * Copyright 2026 Square Inc.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#if canImport(UIKit)

import UIKit
import XCTest

@_spi(ViewEnvironmentWiring) import ViewEnvironmentUI
@testable import WorkflowUI

@MainActor
final class ScreenViewControllerEnvironmentTests: XCTestCase {
    private var window: UIWindow?
    private var originalDefault = false

    override func setUp() {
        super.setUp()
        originalDefault = ScreenViewControllerDefaults.rerendersOnEnvironmentChange
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = true
    }

    override func tearDown() {
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = originalDefault
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    // MARK: 1. Environment-only change

    func test_environmentOnlyChange_rerendersOnceWithSameScreen() throws {
        let screen = TestScreen(id: 1)
        let viewController = try build(RecordingScreenViewController.self, screen: screen)
        host(viewController)
        XCTAssertEqual(viewController.calls.count, 1)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 2 }
        viewController.setNeedsEnvironmentUpdate()
        layout()

        XCTAssertEqual(viewController.calls.count, 2)
        let call = try XCTUnwrap(viewController.calls.last)
        XCTAssertEqual(call.previousScreen, screen)
        XCTAssertEqual(call.screen, screen)
        XCTAssertEqual(call.previousEnvironment.sizeClass, 0)
        XCTAssertEqual(call.environment.sizeClass, 2)

        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 2)

        withExtendedLifetime(customization) {}
    }

    // MARK: 2. Ordinary description update

    func test_descriptionUpdate_rendersOnceAndNotAgainOnLayout() throws {
        let viewController = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)
        XCTAssertEqual(viewController.calls.count, 1)

        RecordingScreenViewController
            .description(for: TestScreen(id: 2), environment: .empty)
            .update(viewController: viewController)
        XCTAssertEqual(viewController.calls.count, 2)
        XCTAssertEqual(viewController.calls.last?.screen, TestScreen(id: 2))

        layout()
        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 2)
    }

    // MARK: 3. performInitialUpdate: false

    func test_withoutInitialUpdate_unchangedEnvironment_doesNotRenderOnFirstLayout() throws {
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            performInitialUpdate: false
        )
        XCTAssertEqual(viewController.calls.count, 0)

        host(viewController)
        forceLayout(viewController)

        XCTAssertEqual(viewController.calls.count, 0)
    }

    func test_withoutInitialUpdate_changedEnvironmentBeforeFirstLayout_rendersOnce() throws {
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            performInitialUpdate: false
        )
        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 3 }
        viewController.setNeedsEnvironmentUpdate()

        host(viewController)
        XCTAssertEqual(viewController.calls.count, 1)
        XCTAssertEqual(viewController.calls.last?.previousEnvironment.sizeClass, 0)
        XCTAssertEqual(viewController.calls.last?.environment.sizeClass, 3)

        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 1)

        withExtendedLifetime(customization) {}
    }

    // MARK: 4. Equivalent environment

    func test_notificationWithNothingChanged_doesNotRerender() throws {
        let viewController = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)

        XCTAssertEqual(viewController.calls.count, 1)
    }

    func test_customizationSettingTheSameValue_doesNotRerender() throws {
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            environment: ViewEnvironment.empty.setting(key: SizeClassKey.self, to: 1)
        )
        host(viewController)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 1 }
        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)

        XCTAssertEqual(viewController.calls.count, 1)

        withExtendedLifetime(customization) {}
    }

    func test_customizationStoringTheDefaultValueForAnUnstoredKey_rerendersOnce() throws {
        // The key is absent from the rendered environment, so storing it, even as its default
        // value, counts as a change. This documents the conservative comparison.
        let viewController = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 0 }
        viewController.setNeedsEnvironmentUpdate()
        layout()
        XCTAssertEqual(viewController.calls.count, 2)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 2)

        withExtendedLifetime(customization) {}
    }

    // MARK: 5. Update, then notify

    func test_updateThenNotify_doesNotRerenderAgain() throws {
        let viewController = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)

        RecordingScreenViewController
            .description(
                for: TestScreen(id: 1),
                environment: ViewEnvironment.empty.setting(key: SizeClassKey.self, to: 2)
            )
            .update(viewController: viewController)
        viewController.setNeedsEnvironmentUpdate()
        XCTAssertEqual(viewController.calls.count, 2)
        XCTAssertEqual(viewController.calls.last?.environment.sizeClass, 2)

        layout()
        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 2)
    }

    // MARK: 6. Notifying from screenDidChange

    func test_notifyingFromScreenDidChange_doesNotLoop() throws {
        let viewController = try build(SelfNotifyingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)
        XCTAssertEqual(viewController.calls.count, 1)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 2 }
        viewController.setNeedsEnvironmentUpdate()
        for _ in 0 ..< 5 {
            forceLayout(viewController)
        }

        XCTAssertEqual(viewController.calls.count, 2)

        withExtendedLifetime(customization) {}
    }

    func test_notifyingFromScreenDidChange_withNonComparableValue_doesNotLoop() throws {
        // A value that can't be compared always looks changed, so a self-notification during
        // `screenDidChange` must not schedule another re-render.
        let viewController = try build(
            SelfNotifyingScreenViewController.self,
            screen: TestScreen(id: 1),
            environment: ViewEnvironment.empty.setting(key: OpaqueValueKey.self, to: OpaqueValue(number: 1))
        )
        host(viewController)
        for _ in 0 ..< 3 {
            forceLayout(viewController)
        }
        XCTAssertEqual(viewController.calls.count, 1)

        viewController.setNeedsEnvironmentUpdate()
        for _ in 0 ..< 3 {
            forceLayout(viewController)
        }
        XCTAssertEqual(viewController.calls.count, 2)
    }

    // MARK: 7. Nesting through DescribedViewController

    func test_nestedScreen_parentAndChildEachRerenderOnce() throws {
        let parent = try build(
            ParentScreenViewController.self,
            screen: ParentScreen(child: TestScreen(id: 1))
        )
        host(parent)
        let child = try XCTUnwrap(parent.described.currentViewController as? RecordingScreenViewController)

        let parentCallsBefore = parent.calls.count
        let childCallsBefore = child.calls.count

        let customization = parent.addEnvironmentCustomization { $0.sizeClass = 2 }
        parent.setNeedsEnvironmentUpdate()
        layout()

        XCTAssertEqual(parent.calls.count, parentCallsBefore + 1)
        XCTAssertEqual(child.calls.count, childCallsBefore + 1)
        XCTAssertEqual(parent.calls.last?.environment.sizeClass, 2)
        XCTAssertEqual(child.calls.last?.environment.sizeClass, 2)
        XCTAssertEqual(child.calls.last?.previousEnvironment.sizeClass, 0)

        forceLayout(parent)
        forceLayout(child)
        XCTAssertEqual(parent.calls.count, parentCallsBefore + 1)
        XCTAssertEqual(child.calls.count, childCallsBefore + 1)

        withExtendedLifetime(customization) {}
    }

    // MARK: 8. Container changing a child's environment during layout

    func test_containerChangingChildEnvironmentInViewDidLayoutSubviews_rerendersInSameLayoutPass() throws {
        let child = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        let container = ThresholdContainerViewController(child: child, thresholdWidth: 700)
        // Not the window's root, so the window can't resize the container behind the test's back.
        let root = UIViewController()
        host(root)
        root.addChild(container)
        container.view.frame = root.view.bounds
        root.view.addSubview(container.view)
        container.didMove(toParent: root)
        layout()
        XCTAssertEqual(child.calls.count, 1)
        XCTAssertNil(container.customization)

        container.view.frame.size.width = 800
        layout()

        XCTAssertNotNil(container.customization)
        let callsAfterOneLayoutPass = child.calls.count
        XCTAssertEqual(callsAfterOneLayoutPass, 2, "Re-render did not happen within the same layoutIfNeeded call")
        XCTAssertEqual(child.calls.last?.environment.sizeClass, 2)

        layout()
        forceLayout(child)
        XCTAssertEqual(child.calls.count, 2)
    }

    func test_windowResizeChangingChildEnvironmentInViewDidLayoutSubviews_rerendersInSameLayoutPass() throws {
        let child = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        let container = ThresholdContainerViewController(child: child, thresholdWidth: 700)
        let window = host(container)
        XCTAssertEqual(child.calls.count, 1)

        window.frame.size.width = 800
        window.layoutIfNeeded()

        XCTAssertEqual(container.view.bounds.width, 800)
        XCTAssertNotNil(container.customization)
        XCTAssertEqual(child.calls.count, 2, "Re-render did not happen within the same layoutIfNeeded call")
    }

    // MARK: 9. Opting in and out

    func test_defaultOff_doesNotRerenderOnEnvironmentOnlyChange() throws {
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = false

        let viewController = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 2 }
        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)

        XCTAssertEqual(viewController.calls.count, 1)

        withExtendedLifetime(customization) {}
    }

    func test_defaultOff_subclassOptingIn_rerenders() throws {
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = false

        let viewController = try build(OptedInScreenViewController.self, screen: TestScreen(id: 1))
        host(viewController)

        let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 2 }
        viewController.setNeedsEnvironmentUpdate()
        layout()

        XCTAssertEqual(viewController.calls.count, 2)
        XCTAssertEqual(viewController.calls.last?.environment.sizeClass, 2)

        withExtendedLifetime(customization) {}
    }

    func test_defaultIsReadWhenTheViewControllerIsCreated() throws {
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = false
        let createdWhileOff = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))

        ScreenViewControllerDefaults.rerendersOnEnvironmentChange = true
        let createdWhileOn = try build(RecordingScreenViewController.self, screen: TestScreen(id: 1))

        for viewController in [createdWhileOff, createdWhileOn] {
            host(viewController)
            let customization = viewController.addEnvironmentCustomization { $0.sizeClass = 2 }
            viewController.setNeedsEnvironmentUpdate()
            layout()
            forceLayout(viewController)
            withExtendedLifetime(customization) {}
        }

        XCTAssertEqual(createdWhileOff.calls.count, 1)
        XCTAssertEqual(createdWhileOn.calls.count, 2)
    }

    // MARK: 10. Values that cannot be compared

    func test_nonEquatableStructValue_isTreatedAsChanged() throws {
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            environment: ViewEnvironment.empty.setting(key: OpaqueValueKey.self, to: OpaqueValue(number: 1))
        )
        host(viewController)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 2)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        XCTAssertEqual(viewController.calls.count, 3)
    }

    func test_closureValue_isTreatedAsChanged() throws {
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            environment: ViewEnvironment.empty.setting(key: ClosureKey.self, to: {})
        )
        host(viewController)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)

        XCTAssertEqual(viewController.calls.count, 2)
    }

    func test_classValue_isComparedByIdentity() throws {
        let reference = Reference()
        let viewController = try build(
            RecordingScreenViewController.self,
            screen: TestScreen(id: 1),
            environment: ViewEnvironment.empty.setting(key: ReferenceKey.self, to: reference)
        )
        host(viewController)

        viewController.setNeedsEnvironmentUpdate()
        layout()
        forceLayout(viewController)
        XCTAssertEqual(viewController.calls.count, 1)

        let otherReference = Reference()
        let customization = viewController.addEnvironmentCustomization { $0[ReferenceKey.self] = otherReference }
        viewController.setNeedsEnvironmentUpdate()
        layout()
        XCTAssertEqual(viewController.calls.count, 2)

        withExtendedLifetime(customization) {}
    }
}

// MARK: - Helpers

extension ScreenViewControllerEnvironmentTests {
    private func build<S: Screen, VC: ScreenViewController<S>>(
        _ type: VC.Type,
        screen: S,
        environment: ViewEnvironment = .empty,
        performInitialUpdate: Bool = true
    ) throws -> VC {
        let description = VC.description(
            for: screen,
            environment: environment,
            performInitialUpdate: performInitialUpdate
        )
        return try XCTUnwrap(description.buildViewController() as? VC)
    }

    @discardableResult
    private func host(_ viewController: UIViewController) -> UIWindow {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 600, height: 600))
        window.rootViewController = viewController
        window.makeKeyAndVisible()
        window.layoutIfNeeded()
        self.window = window
        return window
    }

    private func layout() {
        window?.layoutIfNeeded()
    }

    private func forceLayout(_ viewController: UIViewController) {
        viewController.view.setNeedsLayout()
        window?.layoutIfNeeded()
    }
}

private enum SizeClassKey: ViewEnvironmentKey {
    static var defaultValue: Int { 0 }
}

extension ViewEnvironment {
    fileprivate var sizeClass: Int {
        get { self[SizeClassKey.self] }
        set { self[SizeClassKey.self] = newValue }
    }
}

private struct OpaqueValue {
    var number: Int
}

private enum OpaqueValueKey: ViewEnvironmentKey {
    static var defaultValue: OpaqueValue { OpaqueValue(number: 0) }
}

private enum ClosureKey: ViewEnvironmentKey {
    static var defaultValue: () -> Void { {} }
}

private final class Reference {}

private enum ReferenceKey: ViewEnvironmentKey {
    static var defaultValue: Reference { Reference() }
}

private struct TestScreen: Screen, Equatable {
    var id: Int

    func viewControllerDescription(environment: ViewEnvironment) -> ViewControllerDescription {
        RecordingScreenViewController.description(for: self, environment: environment)
    }
}

private struct ScreenDidChangeCall<ScreenType> {
    var previousScreen: ScreenType
    var screen: ScreenType
    var previousEnvironment: ViewEnvironment
    var environment: ViewEnvironment
}

private class RecordingScreenViewController: ScreenViewController<TestScreen> {
    private(set) var calls: [ScreenDidChangeCall<TestScreen>] = []

    override func screenDidChange(from previousScreen: TestScreen, previousEnvironment: ViewEnvironment) {
        super.screenDidChange(from: previousScreen, previousEnvironment: previousEnvironment)
        calls.append(
            ScreenDidChangeCall(
                previousScreen: previousScreen,
                screen: screen,
                previousEnvironment: previousEnvironment,
                environment: environment
            )
        )
    }
}

private final class SelfNotifyingScreenViewController: RecordingScreenViewController {
    /// Stops notifying after this many calls, so that a regression fails the test instead of
    /// hanging the test run in an endless layout loop.
    private let maximumNotifyingCalls = 20

    override func screenDidChange(from previousScreen: TestScreen, previousEnvironment: ViewEnvironment) {
        super.screenDidChange(from: previousScreen, previousEnvironment: previousEnvironment)
        if calls.count < maximumNotifyingCalls {
            setNeedsEnvironmentUpdate()
        }
    }
}

private final class OptedInScreenViewController: RecordingScreenViewController {
    override class var rerendersOnEnvironmentChange: Bool { true }
}

private struct ParentScreen: Screen, Equatable {
    var child: TestScreen

    func viewControllerDescription(environment: ViewEnvironment) -> ViewControllerDescription {
        ParentScreenViewController.description(for: self, environment: environment)
    }
}

private final class ParentScreenViewController: ScreenViewController<ParentScreen> {
    let described: DescribedViewController
    private(set) var calls: [ScreenDidChangeCall<ParentScreen>] = []

    required init(screen: ParentScreen, environment: ViewEnvironment) {
        self.described = DescribedViewController(screen: screen.child, environment: environment)
        super.init(screen: screen, environment: environment)
        addChild(described)
        described.didMove(toParent: self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        described.view.frame = view.bounds
        view.addSubview(described.view)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        described.view.frame = view.bounds
    }

    override func screenDidChange(from previousScreen: ParentScreen, previousEnvironment: ViewEnvironment) {
        super.screenDidChange(from: previousScreen, previousEnvironment: previousEnvironment)
        calls.append(
            ScreenDidChangeCall(
                previousScreen: previousScreen,
                screen: screen,
                previousEnvironment: previousEnvironment,
                environment: environment
            )
        )
        described.update(screen: screen.child, environment: environment)
    }
}

/// Stands in for a UIKit container, such as a split view, that changes its child's environment
/// when its own size crosses a threshold.
private final class ThresholdContainerViewController: UIViewController {
    let child: UIViewController
    let thresholdWidth: CGFloat
    private(set) var customization: ViewEnvironmentCustomizationLifetime?

    init(child: UIViewController, thresholdWidth: CGFloat) {
        self.child = child
        self.thresholdWidth = thresholdWidth
        super.init(nibName: nil, bundle: nil)
        addChild(child)
        child.didMove(toParent: self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        child.view.frame = view.bounds
        view.addSubview(child.view)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        child.view.frame = view.bounds

        if customization == nil, view.bounds.width > thresholdWidth {
            customization = child.addEnvironmentCustomization { $0.sizeClass = 2 }
            child.setNeedsEnvironmentUpdate()
        }
    }
}

#endif
