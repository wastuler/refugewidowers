import UIKit
import UserNotifications
import Observation
import FirebaseCore
import FirebaseMessaging

/// Hooks the app into iOS notifications through Firebase Cloud Messaging.
/// - Asks permission, registers with APNs and hands the FCM token to the store to save.
/// - Subscribes every device to the "all" topic (messages sent to Everyone).
/// - Shows banners while the app is open; tapping one opens the Inbox.
/// - Keeps the app-icon badge equal to the unread message count.
@Observable
final class PushManager: NSObject, UNUserNotificationCenterDelegate, MessagingDelegate {
    static let shared = PushManager()

    var authorization: UNAuthorizationStatus = .notDetermined
    /// Set when the member taps a team-message notification; RootView opens the Inbox.
    var openInboxRequested = false

    @ObservationIgnored private(set) var fcmToken: String?
    /// The store sets this once signed in; called now if a token already exists.
    @ObservationIgnored var onToken: ((String) -> Void)? {
        didSet { if let fcmToken { onToken?(fcmToken) } }
    }

    /// Push needs Firebase (GoogleService-Info.plist in the app).
    var isAvailable: Bool { FirebaseService.hasConfigFile }
    var isEnabled: Bool { authorization == .authorized || authorization == .provisional }

    func configure(application: UIApplication) {
        UNUserNotificationCenter.current().delegate = self
        guard isAvailable else { return }
        if FirebaseApp.app() == nil { FirebaseApp.configure() }
        Messaging.messaging().delegate = self
        Task { @MainActor in
            await refreshStatus()
            if isEnabled { application.registerForRemoteNotifications() }
        }
    }

    /// Shows the iOS permission prompt (first time) and registers for push.
    @MainActor
    func requestPermission() async {
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .badge, .sound])) ?? false
        await refreshStatus()
        if granted && isAvailable { UIApplication.shared.registerForRemoteNotifications() }
    }

    @MainActor
    func refreshStatus() async {
        authorization = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    func setAPNSToken(_ token: Data) {
        guard isAvailable else { return }
        Messaging.messaging().apnsToken = token
    }

    func setBadge(_ count: Int) {
        UNUserNotificationCenter.current().setBadgeCount(count) { _ in }
    }

    // MARK: MessagingDelegate

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let fcmToken else { return }
        self.fcmToken = fcmToken
        onToken?(fcmToken)
        Messaging.messaging().subscribe(toTopic: "all") { error in
            if let error { print("Topic subscribe failed: \(error)") }
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if response.notification.request.content.userInfo["type"] as? String == "teamMessage" {
            DispatchQueue.main.async { self.openInboxRequested = true }
        }
        completionHandler()
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PushManager.shared.configure(application: application)
        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushManager.shared.setAPNSToken(deviceToken)
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("APNs registration failed: \(error.localizedDescription)")
    }
}
