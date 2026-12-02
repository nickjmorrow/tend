import SwiftUI
import TendUI

@main
struct TendMacApp: App {
    var body: some Scene {
        WindowGroup {
            TendRootView()
                .frame(minWidth: 960, minHeight: 600)
        }
        .defaultSize(width: 1280, height: 820)
    }
}
