import Foundation

/// Photographer's calculators — pure optics/timing formulas (no fake, textbook-verified).
enum PhotoMath {
    /// Hyperfocal distance (meters). f in mm, aperture N (f-number), circle of confusion in mm.
    static func hyperfocal(focal: Double, aperture: Double, coc: Double = 0.03) -> Double {
        ((focal * focal) / (aperture * coc) + focal) / 1000.0
    }
    /// Depth of field near/far limits (meters) for a focus distance (meters).
    static func depthOfField(focal: Double, aperture: Double, distance: Double, coc: Double = 0.03)
        -> (near: Double, far: Double) {
        let H = hyperfocal(focal: focal, aperture: aperture, coc: coc) * 1000   // mm
        let s = distance * 1000                                                 // mm
        let near = (H * s) / (H + (s - focal))
        let farDen = H - (s - focal)
        let far = farDen <= 0 ? Double.infinity : (H * s) / farDen
        return (near/1000, far/1000)
    }
    /// New shutter time (seconds) after stacking N stops of ND on a base shutter time.
    static func ndShutter(base: Double, stops: Double) -> Double { base * pow(2, stops) }
    /// Equivalent shutter (seconds) when changing aperture/ISO by a number of stops (positive = brighter exposure → faster shutter).
    static func equivalentShutter(base: Double, stops: Double) -> Double { base / pow(2, stops) }
    /// Time-lapse: frames captured and resulting clip length (seconds).
    static func timelapse(durationSeconds: Double, intervalSeconds: Double, fps: Double)
        -> (frames: Int, clipSeconds: Double) {
        let frames = Int((durationSeconds / intervalSeconds).rounded(.down))
        return (frames, Double(frames) / fps)
    }
    /// Max shutter (seconds) before stars trail — 500 rule (and stricter NPF-ish via divisor).
    static func maxStarShutter(focal: Double, cropFactor: Double = 1.0, rule: Double = 500) -> Double {
        rule / (focal * cropFactor)
    }
}
