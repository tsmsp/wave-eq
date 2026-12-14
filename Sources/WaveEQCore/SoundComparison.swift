import Foundation

/// Session-local comparison slots. Switching saves the outgoing working sound.
public struct SoundComparison: Equatable, Sendable {
    public enum Slot: String, CaseIterable, Sendable { case a = "A", b = "B" }
    public private(set) var active: Slot?
    public private(set) var a: SoundSnapshot?
    public private(set) var b: SoundSnapshot?
    public init() {}
    public func snapshot(in slot: Slot) -> SoundSnapshot? { slot == .a ? a : b }
    public mutating func capture(_ sound: SoundSnapshot,in slot: Slot) {
        guard sound.valid else { return }
        if slot == .a { a = sound } else { b = sound }
        active = slot
    }
    public mutating func switchTo(_ slot: Slot,current: SoundSnapshot) -> SoundSnapshot? {
        guard slot != active, let target = snapshot(in: slot), target.valid, current.valid else { return nil }
        if let active {
            if active == .a { a = current } else { b = current }
        }
        active = slot
        return target
    }
}
