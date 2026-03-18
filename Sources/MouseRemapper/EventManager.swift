import Foundation
import ApplicationServices
import os.log

/// Handles the global `CGEventTap` and updates shared `AppState`.
///
/// Note: this is Step 2 (log mouse button presses). Intercept/suppress behavior
/// comes later in MappingEngine (Step 5).
final class EventManager {
    private static let logger = Logger(subsystem: "MouseRemapper", category: "EventManager")

    private weak var appState: AppState?
    private weak var mappingEngine: MappingEngine?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    init(appState: AppState, mappingEngine: MappingEngine? = nil) {
        self.appState = appState
        self.mappingEngine = mappingEngine
    }

    func start() {
        guard eventTap == nil else { return }

        // The app must be authorized via Accessibility permissions to monitor/intercept input.
        guard AXIsProcessTrusted() else {
            EventManager.logger.notice("Accessibility permission not granted; not starting event tap.")
            return
        }

        // Listen to basic mouse button press/release events globally.
        let eventTypes: [CGEventType] = [
            .leftMouseDown, .leftMouseUp,
            .rightMouseDown, .rightMouseUp,
            .otherMouseDown, .otherMouseUp,
            .tapDisabledByTimeout, .tapDisabledByUserInput
        ]

        let mask = eventTypes.reduce(CGEventMask(0)) { partial, type in
            // `CGEventType.rawValue` is an Int32; cast to UInt64 for bit operations.
            partial | (CGEventMask(1) << CGEventMask(UInt64(type.rawValue)))
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let manager = Unmanaged<EventManager>.fromOpaque(refcon).takeUnretainedValue()
            return manager.handleEvent(type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: userInfo
        ) else {
            EventManager.logger.error("Failed to create CGEventTap")
            return
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source

        if let source {
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }

        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        guard let tap = eventTap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)

        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }

        runLoopSource = nil
        eventTap = nil
    }

    deinit {
        stop()
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .leftMouseDown:
            publishLastDetectedButton(1)
            if mappingEngine?.handleMouseButtonDown(1) == true { return nil }
            return Unmanaged.passUnretained(event)
        case .leftMouseUp:
            publishLastDetectedButton(1)
            return Unmanaged.passUnretained(event)
        case .rightMouseDown:
            publishLastDetectedButton(2)
            if mappingEngine?.handleMouseButtonDown(2) == true { return nil }
            return Unmanaged.passUnretained(event)
        case .rightMouseUp:
            publishLastDetectedButton(2)
            return Unmanaged.passUnretained(event)
        case .otherMouseDown:
            let raw = event.getIntegerValueField(.mouseEventButtonNumber)
            // For `otherMouseDown`, Quartz uses `mouseEventButtonNumber` to represent the
            // "other" button index (e.g. physical mouse button 3/4/5). Translate that into
            // logical button numbers where:
            //  - left  = 1
            //  - right = 2
            //  - first other button becomes 3
            let button = otherButtonLogicalNumber(raw: raw)
            publishLastDetectedButton(button)
            if mappingEngine?.handleMouseButtonDown(button) == true { return nil }
            return Unmanaged.passUnretained(event)
        case .otherMouseUp:
            let raw = event.getIntegerValueField(.mouseEventButtonNumber)
            publishLastDetectedButton(otherButtonLogicalNumber(raw: raw))
            return Unmanaged.passUnretained(event)

        // When Accessibility authorization is revoked/disabled, Quartz may disable taps.
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)

        default:
            // For Step 2, we update state for both down and up events.
            return Unmanaged.passUnretained(event)
        }
    }

    private func publishLastDetectedButton(_ button: Int) {
        DispatchQueue.main.async { [weak self] in
            self?.appState?.lastDetectedButton = button
        }
    }

    private func otherButtonLogicalNumber(raw: Int64) -> Int {
        // Empirically, `raw` behaves like a 1-based index for "other mouse buttons".
        // Example expectation:
        //   raw=1 => physical button 3
        //   raw=2 => physical button 4
        //   raw=3 => physical button 5
        let otherIndex = max(1, Int(raw))
        return otherIndex + 2
    }
}

