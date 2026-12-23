import AppIntents
import SwiftUI
import UIKit

enum VPNAction: String {
  case connect, disconnect, servers
}

@MainActor
final class VPNShortcuts: ObservableObject {
  static let shared = VPNShortcuts()
  @Published private(set) var pending: VPNAction?

  func enqueue(_ action: VPNAction) {
    pending = action
  }

  func take() -> VPNAction? {
    defer { pending = nil }
    return pending
  }

  func receive(_ item: UIApplicationShortcutItem) -> Bool {
    guard let action = VPNAction(rawValue: item.type) else { return false }
    enqueue(action)
    return true
  }

  func install() {
    UIApplication.shared.shortcutItems = [
      UIApplicationShortcutItem(type: "connect", localizedTitle: "Подключить VPN", localizedSubtitle: "Выбранный сервер", icon: UIApplicationShortcutIcon(systemImageName: "power")),
      UIApplicationShortcutItem(type: "servers", localizedTitle: "Сменить сервер", localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "globe")),
      UIApplicationShortcutItem(type: "disconnect", localizedTitle: "Отключить VPN", localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "power.circle"))
    ]
  }
}

final class QuickActionDelegate: NSObject, UIApplicationDelegate {
  func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
    let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
    configuration.delegateClass = QuickActionScene.self
    return configuration
  }
}

final class QuickActionScene: NSObject, UIWindowSceneDelegate {
  func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
    if let item = options.shortcutItem { _ = VPNShortcuts.shared.receive(item) }
  }

  func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
    completionHandler(VPNShortcuts.shared.receive(shortcutItem))
  }
}

struct ConnectSvoi: AppIntent {
  static var title: LocalizedStringResource = "Подключить VPN"
  static var openAppWhenRun: Bool = true
  @MainActor func perform() async throws -> some IntentResult {
    VPNShortcuts.shared.enqueue(.connect)
    return .result()
  }
}

struct DisconnectSvoi: AppIntent {
  static var title: LocalizedStringResource = "Отключить VPN"
  static var openAppWhenRun: Bool = true
  @MainActor func perform() async throws -> some IntentResult {
    VPNShortcuts.shared.enqueue(.disconnect)
    return .result()
  }
}

struct SelectSvoiServer: AppIntent {
  static var title: LocalizedStringResource = "Сменить сервер"
  static var openAppWhenRun: Bool = true
  @MainActor func perform() async throws -> some IntentResult {
    VPNShortcuts.shared.enqueue(.servers)
    return .result()
  }
}

struct SvoiAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(intent: ConnectSvoi(), phrases: ["Подключить VPN в \(.applicationName)"], shortTitle: "Подключить VPN", systemImageName: "power")
    AppShortcut(intent: SelectSvoiServer(), phrases: ["Сменить сервер в \(.applicationName)"], shortTitle: "Сменить сервер", systemImageName: "globe")
    AppShortcut(intent: DisconnectSvoi(), phrases: ["Отключить VPN в \(.applicationName)"], shortTitle: "Отключить VPN", systemImageName: "power.circle")
  }
}

struct QuickServerPicker: View {
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  @Environment(\.dismiss) private var dismiss
  @Environment(\.svoiColors) private var colors
  @Environment(\.svoiAccent) private var accent
  @AppStorage("mintConnection") private var mintConnection = true
  @State private var query = ""

  private var matches: [SvoiServer] {
    let filter = query.trimmingCharacters(in: .whitespacesAndNewlines)
    return model.servers.filter { server in
      filter.isEmpty || [server.name, server.kind, server.detail, source(server)].joined(separator: " ").localizedCaseInsensitiveContains(filter)
    }
  }

  private func source(_ server: SvoiServer) -> String {
    model.sources.first { $0.id == server.subscriptionID }?.name ?? ""
  }

  var body: some View {
    NavigationStack {
      List {
        if matches.isEmpty { Text("Серверы не найдены").foregroundStyle(SvoiPalette.muted) }
        ForEach(matches) { server in
          Button {
            dismiss()
            Task { await model.connectFromShortcut(server.id) }
          } label: {
            HStack(spacing: 12) {
              ServerFlag(name: server.name, size: 36)
              VStack(alignment: .leading, spacing: 4) {
                Text(displayServerName(server.name)).font(.headline).foregroundStyle(SvoiPalette.text)
                Text([source(server), server.kind].filter { !$0.isEmpty }.joined(separator: " · "))
                  .font(.caption).foregroundStyle(SvoiPalette.muted)
              }
              Spacer(minLength: 4)
              if vpn.connected && vpn.serverID == server.id {
                SvoiGlyph("checkmark.circle.fill", size: 21).foregroundStyle(mintConnection ? SvoiPalette.mint : accent)
              } else if let latency = model.latencies[server.id], latency.contains("мс") {
                Text(latency).font(.caption.monospacedDigit()).foregroundStyle(SvoiPalette.muted)
              }
            }.frame(minHeight: 48).contentShape(Rectangle())
          }.buttonStyle(.plain).disabled(vpn.busy || model.preparingVPN)
            .accessibilityIdentifier("quick-\(server.id)").listRowBackground(colors.surface)
        }
      }
      .scrollContentBackground(.hidden).background(colors.canvas)
      .navigationTitle("Сменить сервер").navigationBarTitleDisplayMode(.inline)
      .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Сервер, протокол или подписка")
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } } }
    }.presentationDetents([.large]).presentationDragIndicator(.visible)
  }
}
