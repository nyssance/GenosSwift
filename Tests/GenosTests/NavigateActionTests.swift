// SPDX-FileCopyrightText: 2018-2026 NY <nyssance@icloud.com>
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
import Testing

@testable import Genos

private struct Profile: NavKey {
  let id: Int
}

@MainActor
struct NavigateActionTests {
  @Test func pushesOntoItsOwnTab() {
    let navigator = Navigator(tabCount: 2)
    let navigate = NavigateAction(navigator: navigator, tab: 1)
    navigate(Profile(id: 1))
    navigate(Profile(id: 2))
    #expect(navigator.paths[0].isEmpty)
    #expect(navigator.paths[1].count == 2)
  }

  @Test func pushGoesToTheSelectedTab() {
    let navigator = Navigator(tabCount: 3)
    navigator.selection = 2
    navigator.push(Profile(id: 1))
    #expect(navigator.paths.map(\.count) == [0, 0, 1])
  }

  @Test func defaultActionOutsideGenosAppDoesNothing() {
    EnvironmentValues().navigate(Profile(id: 1))
  }
}
