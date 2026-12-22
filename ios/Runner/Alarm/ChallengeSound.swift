import AVFoundation

/// Keeps ringing inside the app, from tapping "Scan QR" until the scan works.
/// Unlike a normal app sound, it also plays in silent mode.
final class ChallengeSound {
  private var player: AVAudioPlayer?

  func start(file: String) throws {
    guard player == nil else { return }
    guard let url = Bundle.main.url(forResource: file, withExtension: nil) else {
      throw AlarmFailure.soundMissing(file)
    }
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playback)
    try session.setActive(true)
    let player = try AVAudioPlayer(contentsOf: url)
    player.numberOfLoops = -1
    guard player.play() else { throw AlarmFailure.system("Sound did not start") }
    self.player = player
  }

  func stop() {
    player?.stop()
    player = nil
    try? AVAudioSession.sharedInstance()
      .setActive(false, options: .notifyOthersOnDeactivation)
  }
}
