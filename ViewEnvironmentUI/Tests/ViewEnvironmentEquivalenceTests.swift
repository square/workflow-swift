import ViewEnvironment
import XCTest

final class ViewEnvironmentEquivalenceTests: XCTestCase {
    func test_empty_isEquivalentToEmpty() {
        XCTAssertTrue(ViewEnvironment.empty.isEquivalent(to: .empty))
    }

    func test_sameEquatableValues_areEquivalent() {
        let lhs = ViewEnvironment.empty.setting(key: IntKey.self, to: 1)
        let rhs = ViewEnvironment.empty.setting(key: IntKey.self, to: 1)

        XCTAssertTrue(lhs.isEquivalent(to: rhs))
        XCTAssertTrue(rhs.isEquivalent(to: lhs))
    }

    func test_differentEquatableValues_areNotEquivalent() {
        let lhs = ViewEnvironment.empty.setting(key: IntKey.self, to: 1)
        let rhs = ViewEnvironment.empty.setting(key: IntKey.self, to: 2)

        XCTAssertFalse(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(rhs.isEquivalent(to: lhs))
    }

    func test_multipleKeys_mustAllBeEquivalent() {
        var lhs = ViewEnvironment.empty
        lhs[IntKey.self] = 1
        lhs.testContext.number = 1

        var rhs = lhs
        XCTAssertTrue(lhs.isEquivalent(to: rhs))

        rhs.testContext.number = 2
        XCTAssertFalse(lhs.isEquivalent(to: rhs))
    }

    func test_keyStoredOnOneSideOnly_isNotEquivalent() {
        let stored = ViewEnvironment.empty.setting(key: IntKey.self, to: 1)

        XCTAssertFalse(stored.isEquivalent(to: .empty))
        XCTAssertFalse(ViewEnvironment.empty.isEquivalent(to: stored))
    }

    func test_keyStoredAsItsDefaultValueOnOneSideOnly_isNotEquivalent() {
        let stored = ViewEnvironment.empty.setting(key: IntKey.self, to: IntKey.defaultValue)

        XCTAssertEqual(stored[IntKey.self], ViewEnvironment.empty[IntKey.self])
        XCTAssertFalse(stored.isEquivalent(to: .empty))
    }

    func test_equatableClassValues_areComparedWithEquality() {
        // Two distinct instances that are `==` are only equivalent if the stored comparator
        // resolved to the `Equatable` default rather than the identity default.
        let lhs = ViewEnvironment.empty.setting(key: EquatableReferenceKey.self, to: EquatableReference(id: 1))
        let rhs = ViewEnvironment.empty.setting(key: EquatableReferenceKey.self, to: EquatableReference(id: 1))
        let different = ViewEnvironment.empty.setting(key: EquatableReferenceKey.self, to: EquatableReference(id: 2))

        XCTAssertTrue(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(lhs.isEquivalent(to: different))
    }

    func test_equatableValues_useEqualityThroughProtocolRequirement() {
        func isEquivalentThroughRequirement<Key: ViewEnvironmentKey>(
            _ key: Key.Type,
            _ lhs: Key.Value,
            _ rhs: Key.Value
        ) -> Bool {
            Key.isEquivalent(lhs, rhs)
        }

        XCTAssertTrue(isEquivalentThroughRequirement(IntKey.self, 1, 1))
        XCTAssertFalse(isEquivalentThroughRequirement(IntKey.self, 1, 2))
        XCTAssertTrue(
            isEquivalentThroughRequirement(
                EquatableReferenceKey.self,
                EquatableReference(id: 1),
                EquatableReference(id: 1)
            )
        )
    }

    func test_nonEquatableStructValues_areNeverEquivalent() {
        let value = OpaqueValue(number: 1)
        let lhs = ViewEnvironment.empty.setting(key: OpaqueValueKey.self, to: value)
        let rhs = ViewEnvironment.empty.setting(key: OpaqueValueKey.self, to: value)

        XCTAssertFalse(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(lhs.isEquivalent(to: lhs))
    }

    func test_closureValues_areNeverEquivalent() {
        let closure: () -> Void = {}
        let lhs = ViewEnvironment.empty.setting(key: ClosureKey.self, to: closure)
        let rhs = ViewEnvironment.empty.setting(key: ClosureKey.self, to: closure)

        XCTAssertFalse(lhs.isEquivalent(to: rhs))
    }

    func test_nonEquatableClassValues_areComparedByIdentity() {
        let reference = Reference()
        let lhs = ViewEnvironment.empty.setting(key: ReferenceKey.self, to: reference)
        let rhs = ViewEnvironment.empty.setting(key: ReferenceKey.self, to: reference)
        let other = ViewEnvironment.empty.setting(key: ReferenceKey.self, to: Reference())

        XCTAssertTrue(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(lhs.isEquivalent(to: other))
    }

    func test_classInstancesHeldAsProtocolValues_areComparedByIdentity() {
        let reference = Reference()
        let lhs = ViewEnvironment.empty.setting(key: MarkerKey.self, to: reference)
        let rhs = ViewEnvironment.empty.setting(key: MarkerKey.self, to: reference)
        let other = ViewEnvironment.empty.setting(key: MarkerKey.self, to: Reference())
        let structValue = ViewEnvironment.empty.setting(key: MarkerKey.self, to: OpaqueValue(number: 1))

        XCTAssertTrue(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(lhs.isEquivalent(to: other))
        XCTAssertFalse(structValue.isEquivalent(to: structValue))
    }

    func test_customIsEquivalent_isUsed() {
        let lhs = ViewEnvironment.empty.setting(key: CustomComparisonKey.self, to: OpaqueValue(number: 1))
        let rhs = ViewEnvironment.empty.setting(key: CustomComparisonKey.self, to: OpaqueValue(number: 1))
        let different = ViewEnvironment.empty.setting(key: CustomComparisonKey.self, to: OpaqueValue(number: 2))

        XCTAssertTrue(lhs.isEquivalent(to: rhs))
        XCTAssertFalse(lhs.isEquivalent(to: different))
    }
}

// MARK: - Helpers

private enum IntKey: ViewEnvironmentKey {
    static var defaultValue: Int { 0 }
}

private final class EquatableReference: Equatable {
    let id: Int

    init(id: Int) {
        self.id = id
    }

    static func == (lhs: EquatableReference, rhs: EquatableReference) -> Bool {
        lhs.id == rhs.id
    }
}

private enum EquatableReferenceKey: ViewEnvironmentKey {
    static var defaultValue: EquatableReference { EquatableReference(id: 0) }
}

private protocol Marker {}

private struct OpaqueValue: Marker {
    var number: Int
}

private enum MarkerKey: ViewEnvironmentKey {
    static var defaultValue: any Marker { OpaqueValue(number: 0) }
}

private enum OpaqueValueKey: ViewEnvironmentKey {
    static var defaultValue: OpaqueValue { OpaqueValue(number: 0) }
}

private enum ClosureKey: ViewEnvironmentKey {
    static var defaultValue: () -> Void { {} }
}

private final class Reference: Marker {}

private enum ReferenceKey: ViewEnvironmentKey {
    static var defaultValue: Reference { Reference() }
}

private enum CustomComparisonKey: ViewEnvironmentKey {
    static var defaultValue: OpaqueValue { OpaqueValue(number: 0) }

    static func isEquivalent(_ lhs: OpaqueValue, _ rhs: OpaqueValue) -> Bool {
        lhs.number == rhs.number
    }
}
