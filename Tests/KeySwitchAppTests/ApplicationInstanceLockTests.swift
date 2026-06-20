import Foundation
import Testing
@testable import KeySwitchApp

@Test
func allowsOnlyOneApplicationInstancePerIdentifier() {
    let identifier = "pro.jarvise.keyswitch.tests.\(UUID().uuidString)"
    let first = ApplicationInstanceLock(identifier: identifier)
    let second = ApplicationInstanceLock(identifier: identifier)

    #expect(first.acquire())
    #expect(!second.acquire())

    first.release()
    #expect(second.acquire())
    second.release()
}
