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

/// ViewEnvironment acts as a container for values to flow down the view-side
/// of a rendering tree (as opposed to being passed down through Workflows).
///
/// This will often be used by containers to let their children know in what
/// context they’re appearing (for example, a split screen container may set
/// the environment of its two children according to which position they’re
/// appearing in).
public struct ViewEnvironment {
    /// An empty view environment. This should only be used when setting up a
    /// root workflow into a root WorkflowHostingController or when writing tests.
    /// In other scenarios, containers should pass down the ViewEnvironment
    /// value they get from above.
    public static let empty: ViewEnvironment = .init()

    /// Storage of [K.Type: K.Value] where K: ViewEnvironmentKey
    private var storage: [ObjectIdentifier: StoredValue]

    /// Private empty initializer to make the `empty` environment explicit.
    private init() {
        self.storage = [:]
    }

    /// Get or set for the given ViewEnvironmentKey.
    ///
    /// This will typically only be used by the module that provides the
    /// environment value. See documentation for ViewEnvironmentKey for a
    /// usage example.
    public subscript<Key>(key: Key.Type) -> Key.Value where Key: ViewEnvironmentKey {
        get {
            if let value = storage[ObjectIdentifier(key)]?.value as? Key.Value {
                value
            } else {
                Key.defaultValue
            }
        }

        set {
            storage[ObjectIdentifier(key)] = StoredValue(key: key, value: newValue)
        }
    }

    /// Whether this environment holds the same keys as `other`, with equivalent values.
    ///
    /// Values are compared with `ViewEnvironmentKey.isEquivalent(_:_:)`. A key that was set on only
    /// one of the two environments makes them not equivalent, even if the value it was set to is
    /// equivalent to the key's default value.
    public func isEquivalent(to other: ViewEnvironment) -> Bool {
        guard storage.count == other.storage.count else {
            return false
        }

        for (identifier, storedValue) in storage {
            guard let otherStoredValue = other.storage[identifier],
                  storedValue.isEquivalent(to: otherStoredValue)
            else {
                return false
            }
        }

        return true
    }

    /// Returns a new ViewEnvironment with the given value set for the given
    /// environment key.
    ///
    /// This is provided as a convenience for modifying the environment while
    /// passing it down to children screens without the need for an intermediate
    /// mutable value. It is functionally equivalent to the subscript setter.
    public func setting<Key>(key: Key.Type, to value: Key.Value) -> ViewEnvironment where Key: ViewEnvironmentKey {
        var newEnvironment = self
        newEnvironment[key] = value
        return newEnvironment
    }

    /// Returns a new ViewEnvironment with the given value set for the given
    /// key path.
    ///
    /// This is provided as a convenience for modifying the environment while
    /// passing it down to children screens.
    ///
    /// The following are functionally equivalent:
    /// ```
    /// var newEnvironment = environment
    /// newEnvironment.someProperty = 42
    /// ```
    /// and
    /// ```
    /// let newEnvironment = environment.setting(\.someProperty, to: 42)
    /// ```
    ///
    ///
    public func setting<Value>(keyPath: WritableKeyPath<ViewEnvironment, Value>, to value: Value) -> ViewEnvironment {
        var newEnvironment = self
        newEnvironment[keyPath: keyPath] = value
        return newEnvironment
    }
}

extension ViewEnvironment {
    /// A stored value, along with the key it was stored for so that it can be compared.
    private struct StoredValue {
        let key: any ViewEnvironmentKey.Type
        let value: Any

        func isEquivalent(to other: StoredValue) -> Bool {
            Self.isEquivalent(value, other.value, for: key)
        }

        private static func isEquivalent<Key: ViewEnvironmentKey>(
            _ lhs: Any,
            _ rhs: Any,
            for key: Key.Type
        ) -> Bool {
            guard let lhs = lhs as? Key.Value, let rhs = rhs as? Key.Value else {
                return false
            }
            return Key.isEquivalent(lhs, rhs)
        }
    }
}
