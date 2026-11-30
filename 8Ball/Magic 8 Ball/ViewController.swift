//
//  ViewController.swift
//  Magic 8 Ball
//

import UIKit

final class ViewController: UIViewController {

    private let ballImages = (1...5).compactMap { UIImage(named: "ball\($0)") }

    @IBOutlet weak var imageBallView: UIImageView!

    @IBAction private func askTapped(_ sender: UIButton) {
        guard let image = ballImages.randomElement() else { return }
        imageBallView.image = image
    }
}

