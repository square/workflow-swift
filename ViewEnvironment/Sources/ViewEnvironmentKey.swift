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

/// A key into the ViewEnvironment.
///
/// Environment keys are associated with a specific type of value (`Value`) and
/// must declare a default value.
///
/// Typically the key conforming to `ViewEnvironmentKey` will be private, and
/// you are encouraged to provide a convenience accessor on `ViewEnvironment`
/// as in the following example:
///
/// ```
/// private enum ThemeKey: ViewEnvironmentKey {
///     typealias Value = Theme
///     var defaultValue: Theme
/// }
///
/// extension ViewEnvironment {
///     public var theme: Theme {
///         get { self[ThemeKey.self] }
///         set { self[ThemeKey.self] = newValue }
///     }
/// }
/// ```
public protocol ViewEnvironmentKey {
    associatedtype Value

    static var defaultValue: Value { get }

    /// Whether two values for this key are equivalent, so that a change from one to the other
    /// can be ignored.
    ///
    /// `ViewEnvironment.isEquivalent(to:)` uses this to decide whether an environment changed.
    /// Values that are `Equatable` are compared with `==`. Other values are equivalent only when
    /// both are the same class instance, so a key whose values cannot be compared is always
    /// treated as changed. Implement this to compare such values more precisely.
    static func isEquivalent(_ lhs: Value, _ rhs: Value) -> Bool
}

extension ViewEnvironmentKey {
    public static func isEquivalent(_ lhs: Value, _ rhs: Value) -> Bool {
        // Cast to `Any` first: when `Value` is a protocol type, `type(of:)` would otherwise return
        // the protocol's type instead of the type of the instance it holds.
        guard type(of: lhs as Any) is AnyClass, type(of: rhs as Any) is AnyClass else {
            return false
        }
        return (lhs as AnyObject) === (rhs as AnyObject)
    }
}

extension ViewEnvironmentKey where Value: Equatable {
    public static func isEquivalent(_ lhs: Value, _ rhs: Value) -> Bool {
        lhs == rhs
    }
}
