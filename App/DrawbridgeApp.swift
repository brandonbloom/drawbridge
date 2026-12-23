import Inspector
import SwiftUI

@main
struct DrawbridgeApp: App {
  var body: some Scene {
    WindowGroup("Drawbridge Dev") {
      InspectorView()
    }
    .defaultSize(width: 1020, height: 610)
  }
}
