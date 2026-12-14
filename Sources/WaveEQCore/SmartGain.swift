import Foundation

/// Estimates the maximum steady-state magnitude of the actual cascaded peaking filters.
/// This is not loudness normalization, a transient limiter, or a bound on the final mix.
public enum SmartGain {
    private struct Biquad {
        let b0: Double
        let b1: Double
        let b2: Double
        let a1: Double
        let a2: Double

        init(frequency: Double, gain: Double, sampleRate: Double) {
            // Same RBJ peaking design and Q as WaveEQRealtime.
            let w = 2 * Double.pi * frequency / sampleRate
            let a = pow(10,gain/40)
            let alpha = sin(w)/(2*1.41421356)
            let a0 = 1+alpha/a
            b0 = (1+alpha*a)/a0
            b1 = -2*cos(w)/a0
            b2 = (1-alpha*a)/a0
            a1 = b1
            a2 = (1-alpha/a)/a0
        }

        func magnitudeSquared(cosine c: Double, sine s: Double) -> Double {
            // Multiply numerator and denominator by exp(jw) for a compact form.
            let nr = (b0+b2)*c+b1
            let ni = (b0-b2)*s
            let dr = (1+a2)*c+a1
            let di = (1-a2)*s
            return (nr*nr+ni*ni)/max(1e-30,dr*dr+di*di)
        }
    }

    public static func estimatedPeakDB(gains: [Float], sampleRate: Double) -> Float {
        let conservative = gains.reduce(Float(0)) { $0+max(0,$1.isFinite ? $1 : 0) }
        guard gains.count == EQSettings.frequencies.count,
              sampleRate.isFinite, sampleRate >= 8000, sampleRate <= 384000 else { return conservative }
        guard conservative > 0 else { return 0 }
        let filters = zip(EQSettings.frequencies,gains).compactMap { frequency, gain -> Biquad? in
            guard gain.isFinite, abs(gain) >= 0.001, Double(frequency) < sampleRate*0.45 else { return nil }
            return Biquad(frequency: Double(frequency),gain: Double(gain),sampleRate: sampleRate)
        }
        guard !filters.isEmpty else { return 0 }
        var maximum = 0.0
        func evaluate(_ frequency: Double) {
            let w = 2*Double.pi*frequency/sampleRate
            let c = cos(w), s = sin(w)
            var db = 0.0
            for filter in filters {
                db += 10*log10(max(1e-30,filter.magnitudeSquared(cosine: c,sine: s)))
            }
            if db.isFinite { maximum = max(maximum,db) }
        }
        // Dense logarithmic grid plus exact band centers. DC and Nyquist are unity.
        let low = 1.0, high = sampleRate/2
        let span = log(high/low)
        for i in 0...1024 {
            evaluate(low*exp(span*Double(i)/1024))
        }
        for frequency in EQSettings.frequencies where Double(frequency) < sampleRate/2 {
            evaluate(Double(frequency))
        }
        // A small engineering margin covers grid/float error without exceeding the old bound.
        return min(conservative,Float(maximum)+0.5)
    }

    public static func attenuationDB(settings: EQSettings, sampleRate: Double) -> Float {
        guard settings.enabled else { return 0 }
        let peak = settings.expertBands.map { ExpertEQ.estimatedPeakDB($0,sampleRate: sampleRate) } ?? estimatedPeakDB(gains: settings.gains,sampleRate: sampleRate)
        return -max(0,peak+settings.preamp)
    }

    public static func processingGain(settings: EQSettings, sampleRate: Double) -> Float {
        guard settings.enabled else { return 1 }
        return pow(10,(settings.preamp+attenuationDB(settings: settings,sampleRate: sampleRate))/20)
    }
}
