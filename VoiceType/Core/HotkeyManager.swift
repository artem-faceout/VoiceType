import Foundation
import CoreGraphics
import AppKit

class HotkeyManager {
    var onKeyDown: (() -> Void)?
    var onKeyUp: (() -> Void)?

    /// How long the key must be held before triggering recording
    var holdDelay: TimeInterval = 1.0

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fnKeyDown = false
    private var holdTimer: DispatchWorkItem?
    private var holdConfirmed = false
    private var permissionCheckTimer: Timer?

    func start() {
        let trusted = AXIsProcessTrusted()
        print("[HotkeyManager] AXIsProcessTrusted = \(trusted)")

        if !trusted {
            print("[HotkeyManager] Waiting for Accessibility permission...")
            startPermissionPolling()
            return
        }

        createEventTap()
    }

    func stop() {
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = nil
        holdTimer?.cancel()
        holdTimer = nil

        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    func checkAccessibilityPermission() -> Bool {
        return AXIsProcessTrusted()
    }

    func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private func startPermissionPolling() {
        permissionCheckTimer?.invalidate()
        permissionCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            if AXIsProcessTrusted() {
                print("[HotkeyManager] Accessibility permission granted!")
                timer.invalidate()
                self?.permissionCheckTimer = nil
                self?.createEventTap()
            }
        }
    }

    private func handleFnDown() {
        holdConfirmed = false
        holdTimer?.cancel()

        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.fnKeyDown else { return }
            self.holdConfirmed = true
            print("[HotkeyManager] Hold confirmed after \(self.holdDelay)s — triggering onKeyDown")
            self.onKeyDown?()
        }
        holdTimer = work
        DispatchQueue.main.asyncAfter(deadline: .now() + holdDelay, execute: work)
        print("[HotkeyManager] fn DOWN — waiting \(holdDelay)s before recording...")
    }

    private func handleFnUp() {
        if !holdConfirmed {
            // Released before delay elapsed — cancel, no recording
            holdTimer?.cancel()
            holdTimer = nil
            print("[HotkeyManager] fn UP — released before \(holdDelay)s, ignoring")
            return
        }

        holdTimer?.cancel()
        holdTimer = nil
        holdConfirmed = false
        print("[HotkeyManager] fn UP — triggering onKeyUp")
        onKeyUp?()
    }

    private func createEventTap() {
        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)

        let callback: CGEventTapCallBack = { proxy, type, event, userInfo in
            guard let userInfo = userInfo else { return Unmanaged.passRetained(event) }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                print("[HotkeyManager] Tap disabled, re-enabling...")
                if let tap = manager.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
                return Unmanaged.passRetained(event)
            }

            let rawFlags = event.flags.rawValue
            let fnFlag: UInt64 = 0x800000
            let fnDown = (rawFlags & fnFlag) != 0

            // Filter: only react when fn is the ONLY modifier
            // Ignore if ctrl/alt/cmd/shift are also held
            let otherModifiers: UInt64 = 0x10000 | 0x20000 | 0x40000 | 0x80000 | 0x100000  // shift, ctrl, alt, cmd, (right variants)
            let hasOtherModifiers = (rawFlags & otherModifiers) != 0

            if fnDown && !hasOtherModifiers && !manager.fnKeyDown {
                manager.fnKeyDown = true
                DispatchQueue.main.async { manager.handleFnDown() }
            } else if !fnDown && manager.fnKeyDown {
                manager.fnKeyDown = false
                DispatchQueue.main.async { manager.handleFnUp() }
            }

            return Unmanaged.passRetained(event)
        }

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: selfPtr
        ) else {
            print("[HotkeyManager] ERROR: Failed to create event tap. Check Accessibility permissions.")
            return
        }

        self.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        print("[HotkeyManager] Event tap created — listening for fn key (hold \(holdDelay)s to record)")
    }
}
