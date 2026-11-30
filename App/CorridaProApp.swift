import SwiftUI
import UserNotifications

@main
struct CorridaProApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(model)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var model: AppModel
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Início", systemImage: "play.circle") }
            HistoryView()
                .tabItem { Label("Histórico", systemImage: "list.bullet") }
            StatsView()
                .tabItem { Label("Resumo", systemImage: "chart.bar") }
            GoalsView()
                .tabItem { Label("Metas", systemImage: "target") }
        }
        .onReceive(timer) { _ in model.reload() }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let aceitei = UNNotificationAction(identifier: "ACEITEI", title: "✅ Aceitei", options: [])
        let recusei = UNNotificationAction(identifier: "RECUSEI", title: "❌ Recusei", options: [])
        let cat = UNNotificationCategory(identifier: "OFERTA", actions: [aceitei, recusei],
                                         intentIdentifiers: [], options: [])
        center.setNotificationCategories([cat])
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        if let s = info["id"] as? String, let id = UUID(uuidString: s) {
            if response.actionIdentifier == "ACEITEI" {
                Store.shared.setAccepted(id: id, accepted: true)
            } else if response.actionIdentifier == "RECUSEI" {
                Store.shared.setAccepted(id: id, accepted: false)
            }
        }
        completionHandler()
    }
}
