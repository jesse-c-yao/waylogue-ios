import SwiftUI
import UIKit
import WaylogueData

@main
struct WaylogueApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    init() {
        AppLocale.languageCode = AppCopyProvider.currentLanguageCode
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    static var mediaViewerIsActive = false

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        AppDelegate.mediaViewerIsActive ? .allButUpsideDown : .portrait
    }
}
