import SwiftUI
import UserNotifications

final class MuAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        MuFontLoader.registerAll()
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
}

@main
struct MuWorkbenchApp: App {
    @UIApplicationDelegateAdaptor(MuAppDelegate.self) var appDelegate
    @StateObject private var vm = WorkbenchViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme

    var body: some Scene {
        WindowGroup {
            let isDark = (vm.state.settings.theme == .oled) || (systemColorScheme == .dark)
            let mu = buildMuColors(
                style: vm.state.settings.theme,
                accentStyle: vm.state.settings.accent,
                isDark: isDark
            )

            WorkbenchShellView(vm: vm)
                .font(mu.bodyFont(14))
                .environment(\.muColors, mu)
                .preferredColorScheme(vm.state.settings.theme == .oled ? .dark : nil)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        vm.onAppForegrounded()
                    }
                }
        }
    }
}
