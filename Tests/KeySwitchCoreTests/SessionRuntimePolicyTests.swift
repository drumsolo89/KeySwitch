import Testing
@testable import KeySwitchCore

@Test
func activeReadySessionAcceptsGlobalInput() {
    let policy = SessionRuntimePolicy()

    #expect(policy.acceptsGlobalInput(runtimeMode: .ready, sessionActivity: .active))
}

@Test(arguments: [RuntimeMode.stopped, .degraded, .paused])
func nonReadyRuntimeNeverAcceptsGlobalInput(_ mode: RuntimeMode) {
    let policy = SessionRuntimePolicy()

    #expect(!policy.acceptsGlobalInput(runtimeMode: mode, sessionActivity: .active))
}

@Test(arguments: [RuntimeMode.stopped, .degraded, .ready, .paused])
func inactiveSessionNeverAcceptsGlobalInput(_ mode: RuntimeMode) {
    let policy = SessionRuntimePolicy()

    #expect(!policy.acceptsGlobalInput(runtimeMode: mode, sessionActivity: .inactive))
}
