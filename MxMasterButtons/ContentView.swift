import SwiftUI

struct ContentView: View {
    @ObservedObject var interceptor: MouseInterceptor

    @State private var permissionCheckTimer: Timer?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Status
            HStack {
                Circle()
                    .fill(interceptor.isRunning ? .green : .red)
                    .frame(width: 8, height: 8)
                Text(interceptor.isRunning ? "Active" : "Inactive")
                    .font(.headline)
            }

            Divider()

            if !interceptor.isAccessibilityGranted {
                Text("Accessibility permission is required to intercept mouse buttons.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button("Grant Accessibility Permission") {
                    interceptor.requestAccessibility()
                    startPermissionPolling()
                }
            } else {
                Toggle("Intercept Back/Forward", isOn: Binding(
                    get: { interceptor.isRunning },
                    set: { newValue in
                        if newValue {
                            interceptor.start()
                        } else {
                            interceptor.stop()
                        }
                    }
                ))

                Text("Converts MX Master thumb buttons to Cmd+[ / Cmd+]")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
        .padding()
        .frame(width: 260)
        .onAppear {
            interceptor.checkAccessibility()
            if interceptor.isAccessibilityGranted && !interceptor.isRunning {
                interceptor.start()
            }
            if !interceptor.isAccessibilityGranted {
                startPermissionPolling()
            }
        }
        .onDisappear {
            stopPermissionPolling()
        }
    }

    private func startPermissionPolling() {
        stopPermissionPolling()
        permissionCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            Task { @MainActor in
                interceptor.checkAccessibility()
                if interceptor.isAccessibilityGranted {
                    stopPermissionPolling()
                    interceptor.start()
                }
            }
        }
    }

    private func stopPermissionPolling() {
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = nil
    }
}

#Preview {
    ContentView(interceptor: MouseInterceptor())
}
