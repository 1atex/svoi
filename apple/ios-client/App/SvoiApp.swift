import SwiftUI
import UIKit

@main
struct SvoiApp: App {
  @UIApplicationDelegateAdaptor(QuickActionDelegate.self) private var delegate
  @StateObject private var model = SvoiModel()
  @Environment(\.scenePhase) private var scenePhase
  var body: some Scene {
    WindowGroup {
      SvoiRoot(model: model, vpn: model.vpn)
        .preferredColorScheme(.dark)
        .task {
          VPNShortcuts.shared.install()
          #if SVOI_UI_PREVIEW
          if let value = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--shortcut=") }),
             let action = VPNAction(rawValue: String(value.dropFirst("--shortcut=".count))) { VPNShortcuts.shared.enqueue(action) }
          #endif
          await model.initialize()
        }
        .onChange(of: scenePhase) { phase in
          if phase != .active { model.cancelProbes(); SvoiCoreCancelSpeed() }
          if phase == .background { model.suspendForegroundWork() }
          if phase == .active { model.resumeForegroundWork() }
          #if !SVOI_UI_PREVIEW
          if phase == .active && model.ready { Task { await model.vpn.initialize() } }
          #endif
        }
    }
  }
}

struct SvoiRoot: View {
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  @AppStorage("appearance") private var appearance = "amber"
  @AppStorage("colorScheme") private var colorScheme = "dark"
  @AppStorage("uiIconStyle") private var iconStyleName = "outline"
  private var iconStyle: SvoiIconStyle { SvoiIconStyle(rawValue: iconStyleName) ?? .outline }
  @Environment(\.scenePhase) private var phase
  @ObservedObject private var shortcuts = VPNShortcuts.shared
  @State private var choosingServer = false
  #if SVOI_UI_PREVIEW
  @State private var tab = ProcessInfo.processInfo.arguments.contains("--tools") ? 4 : ProcessInfo.processInfo.arguments.contains("--settings") ? 3 : 0
  #else
  @State private var tab = 0
  #endif
  @State private var importing = false
  @State private var importProfile = false
  private var accent: Color { SvoiPalette.accent(appearance) }
  private var colors: SvoiThemeColors { colorScheme == "amoled" ? .amoled : .dark }

  var body: some View {
    Group {
      if model.ready {
        TabView(selection: $tab) {
          NavigationStack {
            ConnectionScreen(model: model, vpn: vpn, add: openImport)
          }.tabItem { Label("Подключение", image: SvoiIconAssets.name("power", style: iconStyle)) }.tag(0)
          NavigationStack {
            ToolsScreen(model: model, vpn: vpn).navigationTitle("Инструменты")
          }.tabItem { Label("Инструменты", image: SvoiIconAssets.name("wrench.and.screwdriver", style: iconStyle)) }.tag(4)
          NavigationStack {
            SettingsScreen(model: model, vpn: vpn, onImport: { openImport(true) }).navigationTitle("Настройки")
          }.tabItem { Label("Настройки", image: SvoiIconAssets.name("slider.horizontal.3", style: iconStyle)) }.tag(3)
        }
        .toolbarBackground(colors.canvas, for: .tabBar, .navigationBar)
        .toolbarBackground(.visible, for: .tabBar, .navigationBar)
        .task(id: [shortcuts.pending?.rawValue ?? "", phase == .active ? "active" : "inactive", importing ? "import" : ""]) {
          await Task.yield()
          if !Task.isCancelled { handleShortcut() }
        }
        .sheet(isPresented: $choosingServer) { QuickServerPicker(model: model, vpn: vpn) }
        .sheet(isPresented: $importing) { ImportSheet(model: model, profile: importProfile) }
      } else {
        VStack(spacing: 24) {
          SvoiBrandMark(size: 64)
          Text("svoi·").font(.system(size: 36, weight: .bold, design: .rounded))
          if model.working { ProgressView("Открываем вашу сеть…").tint(accent) }
          if !model.error.isEmpty {
            SvoiNotice(text: model.error, symbol: "exclamationmark.circle")
            Button("Повторить") { Task { await model.initialize() } }.buttonStyle(SvoiPrimaryButton())
          }
        }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity).background(colors.canvas)
      }
    }
    .environment(\.svoiIconStyle, iconStyle).tint(accent).environment(\.svoiAccent, accent).environment(\.svoiColors, colors).background(colors.canvas)
    #if SVOI_UI_PREVIEW
    .environment(\.sizeCategory, ProcessInfo.processInfo.arguments.contains("--large-type") ? .accessibilityExtraExtraExtraLarge : .large)
    #endif
  }

  private func handleShortcut() {
    guard model.ready, phase == .active, shortcuts.pending != nil else { return }
    if importing { importing = false; return }
    if choosingServer { choosingServer = false }
    guard let action = shortcuts.take() else { return }
    tab = 0
    switch action {
    case .servers:
      if model.servers.isEmpty { openImport(false) } else { choosingServer = true }
    case .connect:
      if model.selected == nil && !vpn.active { openImport(false) }
      else { Task { await model.connectFromShortcut(nil) } }
    case .disconnect:
      Task { await model.disconnectFromShortcut() }
    }
  }

  private func openImport(_ profile: Bool) {
    importProfile = profile
    model.error = ""
    importing = true
  }

}
