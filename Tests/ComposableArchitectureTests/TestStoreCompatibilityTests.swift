import ComposableArchitecture
import XCTest

final class TestStoreCompatibilityTests: BaseTCATestCase {
  @MainActor
  func testDefaultTimeout() async {
    let store = self.makeStore()
    store.timeout = 1_000_000_000

    let task = await store.send(.start)
    await store.receive(.response(42)) { $0 = 42 }
    await task.finish()
    await store.finish()
  }

  @MainActor
  func testNanosecondTimeoutOverloads() async {
    for overload in 0..<4 {
      let store = self.makeStore()
      let task = await store.send(.start)

      switch overload {
      case 0:
        await store.receive(.response(42), timeout: 1_000_000_000) { $0 = 42 }
      case 1:
        await store.receive(
          { $0 == .response(42) }, timeout: 1_000_000_000, assert: { $0 = 42 })
      case 2:
        await store.receive(\.response, timeout: 1_000_000_000) { $0 = 42 }
      default:
        await store.receive(\.response, 42, timeout: 1_000_000_000) { $0 = 42 }
      }

      await task.finish(timeout: 1_000_000_000)
      await store.finish(timeout: 1_000_000_000)
    }
  }

  @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
  @MainActor
  func testDurationTimeoutAdapters() async {
    for overload in 0..<4 {
      let store = self.makeStore()
      let task = await store.send(.start)

      switch overload {
      case 0:
        await store.receive(.response(42), timeout: .milliseconds(1_000)) { $0 = 42 }
      case 1:
        await store.receive(
          { $0 == .response(42) }, timeout: .milliseconds(1_000), assert: { $0 = 42 })
      case 2:
        await store.receive(\.response, timeout: .milliseconds(1_000)) { $0 = 42 }
      default:
        await store.receive(\.response, 42, timeout: .milliseconds(1_000)) { $0 = 42 }
      }

      await task.finish(timeout: .milliseconds(1_000))
      await store.finish(timeout: .milliseconds(1_000))
    }
  }

  @MainActor
  func testZeroTimeoutReportsUnfinishedEffect() async {
    let store = TestStore(initialState: 0) {
      Reduce<Int, Void> { _, _ in
        .run { _ in try await Task.never() }
      }
    }
    let task = await store.send(())

    XCTExpectFailure {
      $0.compactDescription.contains(
        "Expected effects to finish, but there are still effects in-flight")
    }
    await store.finish(timeout: 0)
    await task.cancel()
  }

  @MainActor
  private func makeStore() -> TestStore<Int, Action> {
    TestStore(initialState: 0) {
      Reduce<Int, Action> { state, action in
        switch action {
        case .start:
          return .run { send in await send(.response(42)) }
        case .response(let value):
          state = value
          return .none
        }
      }
    }
  }

  @CasePathable
  fileprivate enum Action: Equatable {
    case start
    case response(Int)
  }
}
