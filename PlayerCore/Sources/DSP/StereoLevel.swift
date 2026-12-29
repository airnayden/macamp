// StereoLevel — how loud the two channels are right now, for the level needles.
//
// The consumer half only: it peeks at the samples the tap has already left in the rings
// and does its arithmetic on the caller's thread. The audio thread never calls in here.
import Accelerate
import Foundation

/// The average loudness of the left and right channel in dBFS (0 is full scale).
public struct StereoLevel: Sendable, Equatable {
    public var left: Float
    public var right: Float

    public init(left: Float, right: Float) {
        self.left = left
        self.right = right
    }

    /// Nothing is playing. Low enough to rest any needle on its pin.
    public static let silence = StereoLevel(left: floor, right: floor)

    /// Quieter than this is all the same to a needle.
    public static let floor: Float = -120
}

public extension SpectrumProvider {
    /// Samples one reading averages over: about 46 ms at 44.1 kHz, long enough that a
    /// bass note does not make the reading tremble with its own wave.
    static let levelWindow = 2048

    /// Consumer (PULL). The loudness of the last ``levelWindow`` samples.
    ///
    /// - Parameter channelCount: how many channels the live stream has, read from the
    ///   engine on the same pull. With one, `right` repeats `left`: the second ring still
    ///   holds the last stereo song's samples and must not be read (see
    ///   ``latestWindow(channel:into:count:)``).
    func latestLevel(channelCount: Int) -> StereoLevel {
        let left = loudness(channel: 0)
        return StereoLevel(left: left, right: channelCount < 2 ? left : loudness(channel: 1))
    }

    private func loudness(channel: Int) -> Float {
        withUnsafeTemporaryAllocation(of: Float.self, capacity: Self.levelWindow) { samples in
            samples.initialize(repeating: 0)
            latestWindow(channel: channel, into: samples, count: Self.levelWindow)
            var average: Float = 0
            guard let base = samples.baseAddress else { return StereoLevel.floor }
            vDSP_rmsqv(base, 1, &average, vDSP_Length(Self.levelWindow))
            guard average.isFinite, average > 0 else { return StereoLevel.floor }
            return max(StereoLevel.floor, 20 * log10(average))
        }
    }
}
