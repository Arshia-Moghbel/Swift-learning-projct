//
//  ViewController.swift
//  EggTimer
//

import AVFoundation
import UIKit
import UserNotifications

final class ViewController: UIViewController {

    @IBOutlet private weak var circularProgressView: CircularProgressView!
    @IBOutlet private weak var timerLabel: UILabel!
    @IBOutlet private weak var statusLabel: UILabel!
    @IBOutlet private weak var pauseButton: UIButton!
    @IBOutlet private weak var resetButton: UIButton!

    private enum Hardness: String {
        case soft = "Soft"
        case medium = "Medium"
        case hard = "Hard"

        var duration: TimeInterval {
            switch self {
            case .soft: return 3 * 60
            case .medium: return 5 * 60
            case .hard: return 8 * 60
            }
        }
    }

    private enum TimerState {
        case idle
        case running
        case paused
        case finished
    }

    private enum StorageKey {
        static let endDate = "eggtimer.endDate"
        static let totalDuration = "eggtimer.totalDuration"
        static let pausedRemaining = "eggtimer.pausedRemaining"
        static let eggLabel = "eggtimer.eggLabel"
    }

    private static let notificationID = "eggtimer.finished"

    private var displayTimer: Timer?
    private var audioPlayer: AVAudioPlayer?
    private var state: TimerState = .idle
    private var totalDuration: TimeInterval = 0
    private var endDate: Date?
    private var pausedRemaining: TimeInterval = 0
    private var eggLabel = ""
    private var lastDisplayedSecond: Int?

    override func viewDidLoad() {
        super.viewDidLoad()
        configureAppearance()
        configureAudioSession()
        prepareAlarmPlayer()
        requestNotificationPermission()
        registerForLifecycleNotifications()
        restoreTimerIfNeeded()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        displayTimer?.invalidate()
    }

    @IBAction private func hardnessSelected(_ sender: UIButton) {
        guard let title = sender.currentTitle, let hardness = Hardness(rawValue: title) else { return }
        startTimer(duration: hardness.duration, label: title)
    }

    @IBAction private func pauseTapped(_ sender: UIButton) {
        switch state {
        case .running:
            pauseTimer()
        case .paused:
            resumeTimer()
        case .idle, .finished:
            break
        }
    }

    @IBAction private func resetTapped(_ sender: UIButton) {
        resetTimer()
    }

    private func configureAppearance() {
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 42, weight: .semibold)
        timerLabel.accessibilityTraits = .updatesFrequently
        statusLabel.accessibilityTraits = .updatesFrequently
        statusLabel.numberOfLines = 2

        circularProgressView.lineWidth = 15
        circularProgressView.trackColor = UIColor.systemOrange.withAlphaComponent(0.14)
        circularProgressView.gradientColors = [.systemOrange, .systemPink]

        [pauseButton, resetButton].forEach { button in
            button?.layer.cornerRadius = 12
            button?.layer.cornerCurve = .continuous
        }
    }

    private func registerForLifecycleNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
    }

    private func startTimer(duration: TimeInterval, label: String) {
        stopAlarm()
        invalidateDisplayTimer()

        totalDuration = duration
        eggLabel = label
        pausedRemaining = 0
        endDate = Date().addingTimeInterval(duration)
        state = .running
        lastDisplayedSecond = nil

        scheduleFinishNotification(after: duration, label: label)
        persistTimer()
        updateInterface()
        startDisplayTimer()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func pauseTimer() {
        guard let endDate else { return }

        pausedRemaining = max(endDate.timeIntervalSinceNow, 0)
        self.endDate = nil
        state = .paused
        invalidateDisplayTimer()
        cancelFinishNotification()
        persistTimer()
        updateInterface()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func resumeTimer() {
        guard pausedRemaining > 0 else {
            finishTimer()
            return
        }

        endDate = Date().addingTimeInterval(pausedRemaining)
        state = .running
        lastDisplayedSecond = nil
        scheduleFinishNotification(after: pausedRemaining, label: eggLabel)
        persistTimer()
        updateInterface()
        startDisplayTimer()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func startDisplayTimer() {
        invalidateDisplayTimer()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.updateInterface() }
        RunLoop.main.add(timer, forMode: .common)
        displayTimer = timer
    }

    private func invalidateDisplayTimer() {
        displayTimer?.invalidate()
        displayTimer = nil
    }

    private func updateInterface() {
        let remaining = remainingTime

        if state == .running, remaining <= 0 {
            finishTimer()
            return
        }

        let shownSeconds = Int(remaining.rounded(.up))
        if lastDisplayedSecond != shownSeconds {
            lastDisplayedSecond = shownSeconds
            timerLabel.text = formattedTime(shownSeconds)
            timerLabel.accessibilityLabel = accessibilityTime(remaining: shownSeconds)
        }

        let progress = totalDuration > 0 ? CGFloat(remaining / totalDuration) : 0
        circularProgressView.setProgress(progress, animated: state == .running)

        switch state {
        case .idle:
            statusLabel.text = "Choose your egg"
            pauseButton.isHidden = true
            resetButton.isEnabled = false
            resetButton.alpha = 0.45
        case .running:
            statusLabel.text = "Cooking \(eggLabel.lowercased()) egg…"
            pauseButton.isHidden = false
            pauseButton.setTitle("Pause", for: .normal)
            resetButton.isEnabled = true
            resetButton.alpha = 1
        case .paused:
            statusLabel.text = "Paused — \(eggLabel.lowercased()) egg"
            pauseButton.isHidden = false
            pauseButton.setTitle("Resume", for: .normal)
            resetButton.isEnabled = true
            resetButton.alpha = 1
        case .finished:
            statusLabel.text = "Egg is ready!"
            pauseButton.isHidden = true
            resetButton.isEnabled = true
            resetButton.alpha = 1
        }
    }

    private var remainingTime: TimeInterval {
        switch state {
        case .running:
            guard let endDate else { return 0 }
            return max(endDate.timeIntervalSinceNow, 0)
        case .paused:
            return pausedRemaining
        case .idle, .finished:
            return 0
        }
    }

    private func finishTimer() {
        guard state == .running || state == .paused else { return }

        invalidateDisplayTimer()
        endDate = nil
        pausedRemaining = 0
        totalDuration = 0
        state = .finished
        clearPersistedTimer()
        cancelFinishNotification()

        lastDisplayedSecond = nil
        updateInterface()
        circularProgressView.setProgress(0, animated: true, duration: 0.35)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        playAlarm()
    }

    private func resetTimer() {
        invalidateDisplayTimer()
        endDate = nil
        pausedRemaining = 0
        totalDuration = 0
        eggLabel = ""
        state = .idle
        lastDisplayedSecond = nil

        stopAlarm()
        clearPersistedTimer()
        cancelFinishNotification()
        updateInterface()
        circularProgressView.setProgress(0, animated: false)
    }

    @objc private func appDidBecomeActive() {
        guard state == .running else { return }
        updateInterface()
        if state == .running { startDisplayTimer() }
    }

    @objc private func appDidEnterBackground() {
        if state == .running || state == .paused { persistTimer() }
    }

    private func restoreTimerIfNeeded() {
        let defaults = UserDefaults.standard
        guard
            let totalDuration = defaults.object(forKey: StorageKey.totalDuration) as? TimeInterval,
            let eggLabel = defaults.string(forKey: StorageKey.eggLabel)
        else {
            resetTimer()
            return
        }

        self.totalDuration = totalDuration
        self.eggLabel = eggLabel

        if let pausedRemaining = defaults.object(forKey: StorageKey.pausedRemaining) as? TimeInterval {
            self.pausedRemaining = pausedRemaining
            state = .paused
            updateInterface()
            return
        }

        guard let endDate = defaults.object(forKey: StorageKey.endDate) as? Date else {
            resetTimer()
            return
        }

        self.endDate = endDate
        state = .running
        if endDate.timeIntervalSinceNow <= 0 {
            finishTimer()
        } else {
            updateInterface()
            startDisplayTimer()
        }
    }

    private func persistTimer() {
        let defaults = UserDefaults.standard
        defaults.set(totalDuration, forKey: StorageKey.totalDuration)
        defaults.set(eggLabel, forKey: StorageKey.eggLabel)

        switch state {
        case .running:
            defaults.set(endDate, forKey: StorageKey.endDate)
            defaults.removeObject(forKey: StorageKey.pausedRemaining)
        case .paused:
            defaults.set(pausedRemaining, forKey: StorageKey.pausedRemaining)
            defaults.removeObject(forKey: StorageKey.endDate)
        case .idle, .finished:
            clearPersistedTimer()
        }
    }

    private func clearPersistedTimer() {
        let defaults = UserDefaults.standard
        [StorageKey.endDate, StorageKey.totalDuration, StorageKey.pausedRemaining, StorageKey.eggLabel]
            .forEach(defaults.removeObject(forKey:))
    }

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            assertionFailure("Could not configure the alarm audio session: \(error)")
        }
    }

    private func prepareAlarmPlayer() {
        guard let url = Bundle.main.url(forResource: "alarm_sound", withExtension: "mp3") else {
            assertionFailure("alarm_sound.mp3 is missing from the app bundle")
            return
        }

        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.prepareToPlay()
        } catch {
            assertionFailure("Could not load the alarm sound: \(error)")
        }
    }

    private func playAlarm() {
        audioPlayer?.currentTime = 0
        audioPlayer?.play()
    }

    private func stopAlarm() {
        audioPlayer?.stop()
        audioPlayer?.currentTime = 0
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, error in
            if let error { print("Notification permission error: \(error)") }
        }
    }

    private func scheduleFinishNotification(after seconds: TimeInterval, label: String) {
        let center = UNUserNotificationCenter.current()
        cancelFinishNotification()

        let content = UNMutableNotificationContent()
        content.title = "Egg is ready! 🥚"
        content.body = "Your \(label.lowercased()) egg is done."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(seconds, 1), repeats: false)
        center.add(UNNotificationRequest(identifier: Self.notificationID, content: content, trigger: trigger)) { error in
            if let error { print("Could not schedule timer notification: \(error)") }
        }
    }

    private func cancelFinishNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Self.notificationID])
    }

    private func formattedTime(_ seconds: Int) -> String {
        String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private func accessibilityTime(remaining seconds: Int) -> String {
        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        return "\(minutes) minutes and \(remainingSeconds) seconds remaining"
    }
}
