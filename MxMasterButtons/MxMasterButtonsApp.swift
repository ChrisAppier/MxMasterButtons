import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let interceptor = MouseInterceptor()

    func applicationDidFinishLaunching(_ notification: Notification) {
        startIntercepting()
    }

    private func startIntercepting() {
        interceptor.checkAccessibility()
        if interceptor.isAccessibilityGranted {
            interceptor.start()
        } else {
            interceptor.requestAccessibility()
            pollForPermission()
        }
    }

    private func pollForPermission() {
        Task {
            while !interceptor.isAccessibilityGranted {
                try? await Task.sleep(for: .seconds(1))
                interceptor.checkAccessibility()
            }
            interceptor.start()
        }
    }
}

@main
struct MxMasterButtonsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("MxMasterButtons", id: "main") {
            Text("MxMasterButtons is running in the background.")
                .padding()
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
    }
}

