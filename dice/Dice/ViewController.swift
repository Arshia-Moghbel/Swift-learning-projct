import UIKit
import AVFoundation

final class ViewController: UIViewController {

    @IBOutlet private weak var firstDiceImageView: UIImageView!
    @IBOutlet private weak var secondDiceImageView: UIImageView!
    @IBOutlet private weak var thirdDiceImageView: UIImageView!

    private let diceImages = (1...6).compactMap { UIImage(named: "dice \($0)") }
    private var audioPlayer: AVAudioPlayer?

    @IBAction private func rollDice(_ sender: UIButton) {
        guard !diceImages.isEmpty else { return }

        firstDiceImageView.image = diceImages.randomElement()
        secondDiceImageView.image = diceImages.randomElement()
        thirdDiceImageView.image = diceImages.randomElement()

        playRollSound()
    }

    private func playRollSound() {
        guard let url = Bundle.main.url(forResource: "Dice Sound", withExtension: "m4a") else {
            return
        }

        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            player.play()
            audioPlayer = player
        } catch {
            assertionFailure("Could not load the bundled dice sound: \(error)")
        }
    }
}

