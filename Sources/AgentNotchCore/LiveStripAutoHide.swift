import Foundation

/// Pure state for the live strip's Dynamic-Island-style auto-hide timer (D47).
/// Holds the deadline for collapsing `.live` back to `.collapsed`, resets on every new attention
/// event, and defers collapsing while the pointer is inside the notch's hot rect so hovering never
/// chases a disappearing target.
public struct LiveStripAutoHide: Sendable, Equatable {
    /// How long an auto-opened live strip stays up before returning to the compact notch.
    public static let defaultDuration: TimeInterval = 5

    public let duration: TimeInterval
    /// Disabled by `--demo bench-*-strip` so CPU benchmarks hold `.live` open (D42).
    public var enabled: Bool
    /// When the live strip should collapse; nil while disarmed or when `enabled == false`.
    public private(set) var deadline: Date?

    public init(duration: TimeInterval = LiveStripAutoHide.defaultDuration, enabled: Bool = true) {
        self.duration = duration
        self.enabled = enabled
    }

    /// Start or reset the auto-hide countdown when an attention event opens or updates `.live`.
    public mutating func arm(at now: Date) {
        deadline = enabled ? now.addingTimeInterval(duration) : nil
    }

    /// Clear any pending deadline (on manual expand, collapse, or empty live sessions).
    public mutating func disarm() {
        deadline = nil
    }

    /// True once the countdown has elapsed and the pointer is outside the hot rect.
    /// If the pointer is inside the hot rect when the deadline passes, returns `false` while
    /// keeping the expired deadline so leaving the hot rect before hover expands still collapses.
    public func shouldCollapse(now: Date, pointerInside: Bool) -> Bool {
        guard enabled, let deadline, now >= deadline else { return false }
        return !pointerInside
    }

    /// Remaining seconds until `deadline`, or nil if disarmed / disabled.
    public func remaining(now: Date) -> TimeInterval? {
        guard enabled, let deadline else { return nil }
        return max(0, deadline.timeIntervalSince(now))
    }
}
