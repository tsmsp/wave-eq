import Foundation

public enum MixerRouting {
    public static func selected(candidates: [String: [UInt32]], active: Set<String>,
                                previous: [String: [UInt32]], volumes: [String: Float],
                                own: Set<UInt32>, limit: Int = 8) -> [String: [UInt32]] {
        let eligible = candidates.keys.filter { active.contains($0) || previous[$0] != nil || (volumes[$0] ?? 1) < 0.999 }
        let ordered = eligible.sorted {
            let a = (volumes[$0] ?? 1) < 0.999, b = (volumes[$1] ?? 1) < 0.999
            if a != b { return a && !b }
            let ap = previous[$0] != nil, bp = previous[$1] != nil
            if ap != bp { return ap && !bp }
            return $0 < $1
        }
        var used = own
        var selected: [String: [UInt32]] = [:]
        for key in ordered {
            guard selected.count < max(0,limit) else { break }
            let ids = Set(candidates[key] ?? []).subtracting(used).sorted()
            guard !ids.isEmpty else { continue }
            selected[key] = ids
            used.formUnion(ids)
        }
        return selected
    }
}
public enum StereoBalance {
    public static func centered(_ value: Float) -> Float {
        guard value.isFinite else { return 0 }
        let clamped = min(1,max(-1,value))
        return abs(clamped) <= 0.06 ? 0 : clamped
    }
}
