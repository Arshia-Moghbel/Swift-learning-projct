import UIKit
import AVFoundation

final class ViewController: UIViewController {

    private var audioPlayer: AVAudioPlayer?

    @IBAction private func keyPressed(_ sender: UIButton) {
        guard let note = sender.currentTitle else { return }
        playSound(named: note)
    }

    private func playSound(named note: String) {
        guard let url = Bundle.main.url(forResource: note, withExtension: "wav") else {
            assertionFailure("Missing bundled sound for note \(note)")
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            audioPlayer = player
        } catch {
            assertionFailure("Could not play note \(note): \(error)")
        }
    }
}
