import Flutter
import UIKit
import UserNotifications

class SceneDelegate: FlutterSceneDelegate {
  /// Bridges to SharedPreferences on the Dart side; the `flutter.` prefix is
  /// what makes the value visible there, so it must stay.
  static let coldTapKey = "flutter.coop_cold_tap"

  private static let destinationKeys = ["deep_link", "target", "url", "deeplink", "link"]
  private static let containerKeys = ["payload", "data"]

  /// Covers the UI while the app is in the background so the snapshot iOS
  /// stores for the app switcher — and replays over the launch screen on the
  /// next cold start — shows the launch artwork instead of the last screen the
  /// player was on.
  private var backgroundCover: UIView?

  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)

    observeBackgroundTransitions()

    guard
      let response = connectionOptions.notificationResponse,
      let destination = Self.destination(
        inside: response.notification.request.content.userInfo
      )
    else { return }

    let defaults = UserDefaults.standard
    defaults.set(destination, forKey: Self.coldTapKey)
    defaults.synchronize()

    #if DEBUG
    NSLog("[coop] stashed a launch destination from a notification tap")
    #endif
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  // MARK: - Background cover

  private func observeBackgroundTransitions() {
    let center = NotificationCenter.default
    center.addObserver(
      self,
      selector: #selector(raiseCover),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    center.addObserver(
      self,
      selector: #selector(dropCover),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )
  }

  private func hostWindow() -> UIWindow? {
    if let window = window { return window }
    return UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }
  }

  @objc private func raiseCover() {
    guard backgroundCover == nil, let window = hostWindow() else { return }

    let cover = UIView(frame: window.bounds)
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.backgroundColor = UIColor.white
    cover.isUserInteractionEnabled = false

    let artwork = UIImageView(image: UIImage(named: "LaunchImage"))
    artwork.contentMode = .center
    artwork.translatesAutoresizingMaskIntoConstraints = false
    cover.addSubview(artwork)
    NSLayoutConstraint.activate([
      artwork.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
      artwork.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
    ])

    window.addSubview(cover)
    // The snapshot is taken right after this callback returns, so the cover has
    // to be on screen by then rather than on the next run loop pass.
    cover.layoutIfNeeded()
    backgroundCover = cover
  }

  @objc private func dropCover() {
    backgroundCover?.removeFromSuperview()
    backgroundCover = nil
  }

  // MARK: - Notification payload

  private static func destination(inside payload: [AnyHashable: Any]) -> String? {
    if let direct = firstDestination(in: payload) { return direct }

    for container in containerKeys {
      if let nested = payload[container] as? [AnyHashable: Any],
         let found = firstDestination(in: nested) {
        return found
      }
    }
    return nil
  }

  private static func firstDestination(in dictionary: [AnyHashable: Any]) -> String? {
    for key in destinationKeys {
      guard let raw = dictionary[key] as? String else { continue }
      let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty,
            let url = URL(string: trimmed),
            let scheme = url.scheme?.lowercased(),
            scheme == "https" || scheme == "http"
      else { continue }
      return trimmed
    }
    return nil
  }
}
