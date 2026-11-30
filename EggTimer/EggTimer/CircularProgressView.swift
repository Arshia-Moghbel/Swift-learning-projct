//
//  CircularProgressView.swift
//  EggTimer
//

import UIKit

/// A circular, gradient-backed progress indicator used by the timer.
final class CircularProgressView: UIView {

    private(set) var progress: CGFloat = 0

    var lineWidth: CGFloat = 14 {
        didSet {
            lineWidth = max(lineWidth, 1)
            updateAppearance()
            setNeedsLayout()
        }
    }

    var trackColor: UIColor = .systemGray5 {
        didSet { updateAppearance() }
    }

    var gradientColors: [UIColor] = [.systemOrange, .systemPink] {
        didSet { updateAppearance() }
    }

    private let trackLayer = CAShapeLayer()
    private let progressLayer = CAShapeLayer()
    private let gradientLayer = CAGradientLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupLayers()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupLayers()
    }

    private func setupLayers() {
        backgroundColor = .clear
        isAccessibilityElement = false

        trackLayer.fillColor = UIColor.clear.cgColor
        trackLayer.lineCap = .round
        layer.addSublayer(trackLayer)

        progressLayer.fillColor = UIColor.clear.cgColor
        progressLayer.lineCap = .round
        progressLayer.strokeEnd = progress

        gradientLayer.startPoint = CGPoint(x: 0, y: 0)
        gradientLayer.endPoint = CGPoint(x: 1, y: 1)
        gradientLayer.mask = progressLayer
        layer.addSublayer(gradientLayer)

        updateAppearance()
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        let radius = max(min(bounds.width, bounds.height) / 2 - lineWidth / 2, 0)
        let path = UIBezierPath(
            arcCenter: CGPoint(x: bounds.midX, y: bounds.midY),
            radius: radius,
            startAngle: -.pi / 2,
            endAngle: 3 * .pi / 2,
            clockwise: true
        ).cgPath

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        trackLayer.frame = bounds
        trackLayer.path = path
        gradientLayer.frame = bounds
        progressLayer.frame = bounds
        progressLayer.path = path
        CATransaction.commit()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateAppearance()
        }
    }

    func setProgress(_ value: CGFloat, animated: Bool = true, duration: CFTimeInterval = 0.2) {
        let newProgress = min(max(value, 0), 1)
        let currentValue = progressLayer.presentation()?.strokeEnd ?? progressLayer.strokeEnd

        progressLayer.removeAnimation(forKey: "progressAnimation")

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        progressLayer.strokeEnd = newProgress
        CATransaction.commit()
        progress = newProgress

        guard animated, duration > 0, currentValue != newProgress else { return }

        let animation = CABasicAnimation(keyPath: "strokeEnd")
        animation.fromValue = currentValue
        animation.toValue = newProgress
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        progressLayer.add(animation, forKey: "progressAnimation")
    }

    private func updateAppearance() {
        trackLayer.strokeColor = trackColor.resolvedColor(with: traitCollection).cgColor
        trackLayer.lineWidth = lineWidth
        progressLayer.lineWidth = lineWidth
        gradientLayer.colors = gradientColors.map { $0.resolvedColor(with: traitCollection).cgColor }
    }
}
