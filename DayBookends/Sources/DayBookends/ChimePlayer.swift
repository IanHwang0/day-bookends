import AVFoundation

/// Plays the bundled chime. Chime.wav is an original placeholder tone made for
/// this project; swap in your own sound with the same file name.
@MainActor
final class ChimePlayer {
    private var player: AVAudioPlayer?

    func play(volume: Double) {
        guard let url = Bundle.module.url(forResource: "Chime", withExtension: "wav") else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.volume = Float(min(max(volume, 0), 1))
            player.prepareToPlay()
            player.play()
            self.player = player
        } catch {
            self.player = nil
        }
    }
}
