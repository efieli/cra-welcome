import AVFoundation

/// The opening's music (resources/brand/welcome/intro.m4a). It is as long as the opening and a little more, starts with the
/// first frame and plays once.
@MainActor
final class WelcomeMusic {
    /// 0 to 1, of the Mac's own volume.
    static var volume: Float = 1
    let player: AVAudioPlayer?

    init() {
        let file = Bundle.main.url(forResource: "intro", withExtension: "m4a", subdirectory: "brand/welcome")
        player = file.flatMap { try? AVAudioPlayer(contentsOf: $0) }
        player?.volume = Self.volume
        player?.prepareToPlay()
    }

    func play() { player?.play() }

    /// Goes quiet over `seconds`, then stops.
    func fade(over seconds: Double) {
        guard let player, player.isPlaying else { return }
        player.setVolume(0, fadeDuration: seconds)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            player.stop()
        }
    }
}
