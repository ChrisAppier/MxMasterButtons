import Cocoa
import Combine
import CoreGraphics

// Virtual key codes for [ and ]
private let kLeftBracketKeyCode: UInt16 = 0x21
private let kRightBracketKeyCode: UInt16 = 0x1E

// MX Master 3S thumb button numbers
private let kBackButton: Int64 = 3
private let kForwardButton: Int64 = 4

/// Manages a CGEventTap that intercepts MX Master 3S back/forward thumb buttons
/// and converts them into Cmd+[ (back) and Cmd+] (forward) keyboard shortcuts.
@MainActor
final class MouseInterceptor: ObservableObject {
    @Published var isRunning = false
    @Published var isAccessibilityGranted = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    func checkAccessibility() {
        isAccessibilityGranted = AXIsProcessTrusted()
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    func start() {
        guard eventTap == nil else { return }
        checkAccessibility()
        guard isAccessibilityGranted else {
            requestAccessibility()
            return
        }

        let eventMask: CGEventMask =
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { proxy, type, event, userInfo -> Unmanaged<CGEvent>? in
                // Handle tap being disabled by the system
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let userInfo {
                        let interceptor = Unmanaged<MouseInterceptor>.fromOpaque(userInfo).takeUnretainedValue()
                        DispatchQueue.main.async {
                            interceptor.reEnableTap()
                        }
                    }
                    return Unmanaged.passUnretained(event)
                }

                let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)

                if type == .otherMouseDown {
                    switch buttonNumber {
                    case kBackButton:
                        postShortcut(keyCode: kLeftBracketKeyCode)
                        return nil
                    case kForwardButton:
                        postShortcut(keyCode: kRightBracketKeyCode)
                        return nil
                    default:
                        break
                    }
                } else if type == .otherMouseUp {
                    if buttonNumber == kBackButton || buttonNumber == kForwardButton {
                        return nil
                    }
                }

                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            print("Failed to create event tap. Accessibility permission may be missing.")
            return
        }

        eventTap = tap

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        isRunning = true
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        if let tap = eventTap {
            CFMachPortInvalidate(tap)
        }
        eventTap = nil
        runLoopSource = nil
        isRunning = false
    }

    func reEnableTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }
}

/// Posts a synthetic Cmd+key keyboard shortcut.
private func postShortcut(keyCode: UInt16) {
    guard let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true),
          let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: false) else {
        return
    }
    keyDown.flags = .maskCommand
    keyUp.flags = .maskCommand
    keyDown.post(tap: .cgSessionEventTap)
    keyUp.post(tap: .cgSessionEventTap)
}
