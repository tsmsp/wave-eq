import Foundation

public enum BoosterPolicy {
    public static func available(limiterEnabled: Bool, routeCount: Int, sharedOnly: Bool) -> Bool {
        limiterEnabled && routeCount == 1 && sharedOnly
    }
    public static func effectiveDB(_ value: Float, limiterEnabled: Bool, routeCount: Int, sharedOnly: Bool) -> Float {
        guard available(limiterEnabled: limiterEnabled,routeCount: routeCount,sharedOnly: sharedOnly),
              value.isFinite else { return 0 }
        return min(12,max(0,value))
    }
}
