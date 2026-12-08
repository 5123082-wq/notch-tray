import Foundation

@main
struct MotionTests {
    static func main() {
        var spring = TrayMotion()
        precondition(TrayMotion.surfaceOpacity(at: 0) == 0)
        precondition(TrayMotion.contentOpacity(at: 0) == 0)
        spring.retarget(open: true)
        for _ in 0..<10 { spring.advance(seconds: 1.0 / 120) }
        let position = spring.value
        let velocity = spring.velocity
        spring.retarget(open: false)
        precondition(spring.value == position && spring.velocity == velocity, "Reversing must preserve both position and velocity")
        spring.advance(seconds: 1.0 / 120)
        precondition(abs(spring.value - position) < 0.1, "No discontinuity on reversal")
        for _ in 0..<120 { spring.advance(seconds: 1.0 / 120) }
        precondition(spring.settled)
        spring.finish()
        precondition(spring.value == 0 && spring.velocity == 0)
        var endpoints: [Double] = []
        for rate in [30, 60, 120] {
            var motion = TrayMotion()
            motion.retarget(open: true)
            for _ in 0..<rate / 3 { motion.advance(seconds: 1.0 / Double(rate)) }
            endpoints.append(motion.value)
        }
        precondition((endpoints.max()! - endpoints.min()!) < 0.000001, "Motion should not depend on display refresh rate")
        precondition(TrayMotion.contentOpacity(at: 1) == 1)
        precondition(TrayMotion.surfaceOpacity(at: 1) == 1)

        // First CADisplayLink callback uses the active display's refresh interval (60/120/144 Hz).
        for rate in [60.0, 120.0, 144.0] {
            let interval = 1.0 / rate
            let step = TrayMotion.frameStep(previousTimestamp: nil, timestamp: 10.0,
                                            targetTimestamp: 10.0 + interval, duration: interval)
            precondition(abs(step - interval) < 0.0000001, "Initial frame step must match \(Int(rate)) Hz interval")
        }
        // End-to-end display-link stream over 0.25s (15 frames @ 60 Hz, 30 @ 120 Hz, 36 @ 144 Hz).
        var linkEndpoints: [Double] = []
        for rate in [60, 120, 144] {
            var motion = TrayMotion()
            motion.retarget(open: true)
            var lastTime: TimeInterval?
            let dt = 1.0 / Double(rate)
            for tick in 0..<(rate / 4) {
                let now = 100.0 + Double(tick) * dt
                let step = TrayMotion.frameStep(previousTimestamp: lastTime, timestamp: now,
                                                targetTimestamp: now + dt, duration: dt)
                lastTime = now
                motion.advance(seconds: step)
            }
            linkEndpoints.append(motion.value)
        }
        precondition((linkEndpoints.max()! - linkEndpoints.min()!) < 0.000001,
                     "Simulated CADisplayLink stream must match across 60/120/144 Hz from frame 1")
        // Fallbacks and safety clamps.
        precondition(abs(TrayMotion.frameStep(previousTimestamp: nil, timestamp: 5.0,
                                              targetTimestamp: 5.0, duration: 1.0 / 60.0) - (1.0 / 60.0)) < 0.0000001)
        precondition(abs(TrayMotion.frameStep(previousTimestamp: nil, timestamp: 5.0,
                                              targetTimestamp: 5.0, duration: 0) - (1.0 / 60.0)) < 0.0000001)
        precondition(TrayMotion.frameStep(previousTimestamp: nil, timestamp: 5.0,
                                          targetTimestamp: 5.5, duration: 0.5) == 0.05)
        precondition(TrayMotion.frameStep(previousTimestamp: 5.0, timestamp: 5.4,
                                          targetTimestamp: 5.416, duration: 1.0 / 60.0) == 0.05)
        precondition(TrayMotion.frameStep(previousTimestamp: 5.0, timestamp: 5.0,
                                          targetTimestamp: 5.016, duration: 1.0 / 60.0) == 0)
        precondition(TrayMotion.frameStep(previousTimestamp: 5.0, timestamp: 4.9,
                                          targetTimestamp: 5.016, duration: 1.0 / 60.0) == 0)
        print("Motion checks passed: transparent idle, continuous reversal, settled idle, 30/60/120/144 Hz display-link consistency.")
    }
}
