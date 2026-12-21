/*
 * Copyright 2020 Square Inc.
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
import ViewEnvironment
@_spi(ViewEnvironmentWiring) import ViewEnvironmentUI

/// Generic base class that can be subclassed in order to to define a UI implementation that is powered by the
/// given screen type.
///
/// Using this base class, a screen can be implemented as:
/// ```
/// struct MyScreen: Screen {
///     func viewControllerDescription(environment: ViewEnvironment) -> ViewControllerDescription {
///         return MyScreenViewController.description(for: self, environment: environment)
///     }
/// }
///
/// private class MyScreenViewController: ScreenViewController<MyScreen> {
///     override func screenDidChange(from previousScreen: MyScreen, previousEnvironment: ViewEnvironment) {
///         // … update views as necessary
///     }
/// }
/// ```
open class ScreenViewController<ScreenType: Screen>: WorkflowUIViewController {
    public private(set) final var screen: ScreenType

    public final var screenType: Screen.Type {
        ScreenType.self
    }

    @_alwaysEmitIntoClient
    private var previousEnvironment: ViewEnvironment

    @_alwaysEmitIntoClient
    private var needsEnvironmentRerenderCheck = false

    @_alwaysEmitIntoClient
    private var environmentNeedsUpdateObservation: ViewEnvironmentUpdateObservationLifetime?

    /// Whether this view controller calls `screenDidChange(from:previousEnvironment:)` again,
    /// with the same screen, when its `environment` changes without a new screen arriving.
    ///
    /// A container can change a child's environment directly, for example by adding an
    /// environment customization and calling `setNeedsEnvironmentUpdate()`. Without this, the
    /// child doesn't see the new environment until its next screen update. When this is `true`,
    /// the view controller checks for a change on its next layout pass, and re-renders only if the
    /// environment is not equivalent to the one it last rendered with
    /// (see `ViewEnvironment.isEquivalent(to:)`).
    ///
    /// This is read once, when the view controller is created, so a view controller that doesn't
    /// re-render pays nothing for the check.
    ///
    /// Defaults to `ScreenViewControllerDefaults.rerendersOnEnvironmentChange`.
    open class var rerendersOnEnvironmentChange: Bool {
        ScreenViewControllerDefaults.rerendersOnEnvironmentChange
    }

    public required init(screen: ScreenType, environment: ViewEnvironment) {
        self.screen = screen
        self.previousEnvironment = environment
        super.init(nibName: nil, bundle: nil)

        if type(of: self).rerendersOnEnvironmentChange {
            self.environmentNeedsUpdateObservation = addEnvironmentNeedsUpdateObserver { [weak self] _ in
                guard let self else { return }
                self.needsEnvironmentRerenderCheck = true
                viewIfLoaded?.setNeedsLayout()
            }
        }
    }

    @available(*, unavailable)
    public required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public final func update(screen: ScreenType) {
        let previousScreen = self.screen
        self.screen = screen
        let previousEnvironment = previousEnvironment
        self.previousEnvironment = environment
        screenDidChange(from: previousScreen, previousEnvironment: previousEnvironment)

        // Cleared after `screenDidChange`, so an environment update notification sent while it
        // runs doesn't schedule another render. An environment holding a value that can't be
        // compared never looks equivalent, so that would otherwise render on every layout pass.
        needsEnvironmentRerenderCheck = false
    }

    /// Subclasses should override this method in order to update any relevant UI bits when the screen model changes.
    open func screenDidChange(from previousScreen: ScreenType, previousEnvironment: ViewEnvironment) {}

    override open func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()

        guard needsEnvironmentRerenderCheck else { return }
        needsEnvironmentRerenderCheck = false

        guard !environment.isEquivalent(to: previousEnvironment) else { return }

        update(screen: screen)
    }
}

/// Defaults for `ScreenViewController` that apply to every screen type.
///
/// These live on a separate type because `ScreenViewController` is generic and cannot have static
/// stored properties.
public enum ScreenViewControllerDefaults {
    /// The default for `ScreenViewController.rerendersOnEnvironmentChange`.
    ///
    /// Each view controller reads this once, when it is created, so set it before creating the
    /// view controllers it should apply to.
    @MainActor
    public static var rerendersOnEnvironmentChange = false
}

extension ScreenViewController {
    /// Convenience to create a view controller description for the given screen
    /// value. See the example on the comment for ScreenViewController for
    /// usage.
    public final class func description(
        for screen: ScreenType,
        environment: ViewEnvironment,
        performInitialUpdate: Bool = true
    ) -> ViewControllerDescription {
        ViewControllerDescription(
            performInitialUpdate: performInitialUpdate,
            type: self,
            environment: environment,
            build: { self.init(screen: screen, environment: environment) },
            update: { $0.update(screen: screen) }
        )
    }
}

// MARK: SingleScreenContaining

extension ScreenViewController: SingleScreenContaining {
    public var primaryScreen: any Screen {
        screen
    }
}

#endif
