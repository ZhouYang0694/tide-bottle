import AVFoundation
import Foundation

@MainActor
final class TideAudio {
    private var voices: [String: AVAudioPlayer] = [:]

    func stop() { for voice in voices.values where voice.isPlaying { voice.stop() } }

    func play(_ sound: TideSound, rising: Bool) {
        guard sound != .silent else { return }
        let key = sound.rawValue + (rising ? "-up" : "-down")
        if voices[key] == nil {
            voices[key] = try? AVAudioPlayer(data: Self.wave(sound, rising: rising))
            voices[key]?.volume = 0.40
            voices[key]?.prepareToPlay()
        }
        guard let voice = voices[key] else { return }
        voice.currentTime = 0
        voice.play()
    }

    // Short, generated mono PCM cues keep playback entirely inside the app.
    static func wave(_ sound: TideSound, rising: Bool) -> Data {
        let rate = 22_050
        let count = Int(Double(rate) * (sound == .glass ? 0.63 : 0.32))
        var data = Data()
        func tag(_ s: String) { data.append(contentsOf: s.utf8) }
        func write<T: FixedWidthInteger>(_ n: T) {
            var little = n.littleEndian
            Swift.withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        }
        tag("RIFF"); write(UInt32(36 + 2 * count)); tag("WAVE"); tag("fmt ")
        write(UInt32(16)); write(UInt16(1)); write(UInt16(1)); write(UInt32(rate))
        write(UInt32(rate * 2)); write(UInt16(2)); write(UInt16(16))
        tag("data"); write(UInt32(2 * count))
        let pitch = rising ? 1.0 : 0.78
        for i in 0..<count {
            let t = Double(i) / Double(rate)
            let onset = min(1, t / 0.006)
            let fade = min(1, Double(count - 1 - i) / (0.025 * Double(rate)))
            let sample: Double
            if sound == .glass {
                let phase = 2 * Double.pi * 810 * pitch * t
                sample = 0.57 * exp(-7.7 * t) * sin(phase) + 0.14 * exp(-15 * t) * sin(2.61 * phase)
            } else {
                let phase = 2 * Double.pi * pitch * (1090 * t - 25 * (1 - exp(-32 * t)))
                sample = 0.68 * exp(-16 * t) * sin(phase) + 0.09 * exp(-30 * t) * sin(2 * phase)
            }
            write(Int16(30_000 * onset * fade * sample))
        }
        return data
    }
}
