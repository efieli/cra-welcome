import AVFoundation

/// The sound of one of the C's motions (resources/brand/welcome): the smile's in the opening, the kick's on "No account".
@MainActor
final class WelcomeEffect {
    enum Name: String { case smile, kick }
    /// Under the music, in decibels below the files' own level.
    static let level: Double = -10
    static var volume: Float { Float(pow(10, level / 20)) }
    /// Both files start this many seconds before the C first moves.
    static let lead: Double = 0.4

    let player: AVAudioPlayer?
    private var starts: TimeInterval?

    init(_ name: Name) {
        let file = Bundle.main.url(forResource: name.rawValue, withExtension: "m4a", subdirectory: "brand/welcome")
        player = file.flatMap { try? AVAudioPlayer(contentsOf: $0) }
        player?.volume = Self.volume
        player?.prepareToPlay()
    }

    /// Plays once, timed so that the C's first move is `seconds` from now. Kept by the sound output's own clock.
    func play(motionIn seconds: Double) {
        guard let player else { return }
        let wait = seconds - Self.lead
        // Late: what should have been heard by now is left out, so the rest still fits the picture.
        if wait < 0 { player.currentTime = min(-wait, player.duration) }
        let at = player.deviceCurrentTime + max(0, wait)
        starts = at
        player.play(atTime: at)
    }

    /// Goes quiet over `seconds`, then stops. One that hasn't been heard yet never is.
    func fade(over seconds: Double) {
        guard let player, let starts else { return }
        self.starts = nil
        guard player.deviceCurrentTime >= starts else { player.stop(); return }
        guard player.isPlaying else { return }
        player.setVolume(0, fadeDuration: seconds)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            player.stop()
        }
    }
}
