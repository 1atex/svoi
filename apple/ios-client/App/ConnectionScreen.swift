import SwiftUI
import UIKit
import NetworkExtension

struct ConnectionScreen: View {
  @Environment(\.svoiColors) private var colors
  @Environment(\.svoiAccent) private var accent
  @Environment(\.sizeCategory) private var sizeCategory
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  let add: (Bool) -> Void
  @Environment(\.verticalSizeClass) private var verticalSize
  @AppStorage("mintConnection") private var mintConnection = true
  @State private var details = false
  @State private var focusServers = false
  @State private var focusConnection = false
  private var switching: Bool { vpn.connected && model.selected != nil && vpn.serverID != model.selectedID }
  private var busy: Bool { model.preparingVPN || vpn.busy }
  private var online: Bool { vpn.connected && !switching && !busy }
  private var tint: Color { online && mintConnection ? SvoiPalette.mint : accent }
  private var compact: Bool { verticalSize == .compact }
  private var transitionTitle: String {
    if model.preparingVPN { return "Подготовка…" }
    if vpn.status == .disconnecting { return "Отключение…" }
    return "Подключение…"
  }

  var body: some View {
    ScrollViewReader { proxy in
      ServerList(model: model, vpn: vpn, onSelect: { focusConnection.toggle() }, onImport: { add(false) }, header: AnyView(introduction))
        .onChange(of: focusServers) { _ in
          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            proxy.scrollTo("subscription-list", anchor: .top)
          }
        }
        .onChange(of: focusConnection) { _ in
          withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            proxy.scrollTo("connection", anchor: .top)
          }
        }
    }
    .background(colors.canvas).toolbar(.hidden, for: .navigationBar)
    .safeAreaInset(edge: .top, spacing: 0) {
      HStack(spacing: 8) {
        SvoiBrandMark(size: 32)
        Text("SVOI").font(.system(size: 20, weight: .bold, design: .rounded)).tracking(0.7)
          .foregroundStyle(SvoiPalette.text)
        Spacer()
        if !model.servers.isEmpty || vpn.active {
          SvoiIconButton(symbol: "info.circle", label: "О соединении") { details = true }
            .accessibilityIdentifier("connection-details")
        }
        SvoiIconButton(symbol: "plus", label: "Добавить подписку") { add(false) }
          .environment(\.svoiAccent, colors.canvas)
          .background(accent, in: Circle().inset(by: 3))
          .accessibilityIdentifier("add-subscription").disabled(model.working)
      }.padding(.horizontal, 18).padding(.vertical, 4).background(colors.canvas)
    }
    .sheet(isPresented: $details) {
      NavigationStack {
        ScrollView {
          VStack(spacing: 16) {
            SvoiNotice(text: "Все приложения используют VPN. Маршруты из конфигурации подписки сохраняются.", symbol: "shield.lefthalf.filled", warning: false)
            ConnectionTools(vpn: vpn)
          }.padding(20)
        }.background(colors.canvas).navigationTitle("Соединение").navigationBarTitleDisplayMode(.inline)
          .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { details = false } } }
      }
    }
  }

  @ViewBuilder private var introduction: some View {
    if model.servers.isEmpty && !vpn.active { welcome }
    else { connection }
  }

  private var connection: some View {
    VStack(spacing: 8) {
      Group {
        if compact && !sizeCategory.isAccessibilityCategory {
          HStack(spacing: 16) { power; selectedServer }
        } else {
          VStack(spacing: 12) { power; selectedServer }
        }
      }
      .padding(10).padding(.top, compact ? 0 : 6)
      .background {
        ZStack {
          colors.surface
          tint.opacity(online ? 0.13 : 0.06)
          RadialGradient(colors: [tint.opacity(0.14), .clear], center: compact ? .leading : .top,
                         startRadius: 0, endRadius: 240)
        }.clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
      }
      .animation(reduceMotion ? nil : .easeInOut(duration: 0.32), value: online)
      if switching && !busy {
        Button {
          Task { do { try await vpn.disconnect() } catch { model.error = error.localizedDescription } }
        } label: {
          let current = model.servers.first { $0.id == vpn.serverID }
          Text(current.map { "Отключить VPN · " + displayServerName($0.name) } ?? "Отключить текущий VPN")
            .font(.footnote.weight(.medium)).frame(minHeight: 44)
        }
      }
      if !vpn.error.isEmpty && vpn.error != model.error { SvoiNotice(text: vpn.error, symbol: "exclamationmark.circle") }
    }.padding(.top, 4).padding(.bottom, 6)
  }

  private var selectedServer: some View {
    let server = model.selected
    let name = displayServerName(server?.name ?? "Текущее соединение")
    let subtitle = server?.routeLabel ?? "VPN"
    return Button { focusServers.toggle() } label: {
      HStack(spacing: 10) {
        if !sizeCategory.isAccessibilityCategory { ServerFlag(name: server?.name ?? "", size: 38) }
        VStack(alignment: .leading, spacing: 4) {
          Text(name).font(.headline).foregroundStyle(SvoiPalette.text)
          Text(subtitle).font(.caption).foregroundStyle(SvoiPalette.muted)
        }.multilineTextAlignment(.leading).lineLimit(sizeCategory.isAccessibilityCategory ? nil : 2)
          .frame(maxWidth: .infinity, alignment: .leading)
        if let result = model.latencies[model.selectedID], result.contains("мс"), !sizeCategory.isAccessibilityCategory {
          Text(result).font(.caption.weight(.semibold).monospacedDigit()).foregroundStyle(tint)
            .padding(.horizontal, 9).padding(.vertical, 6).background(tint.opacity(0.11), in: Capsule())
            .fixedSize()
        }
        SvoiGlyph("chevron.down", size: 14).foregroundStyle(SvoiPalette.muted)
          .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
      }.padding(.horizontal, 14).padding(.vertical, 12).frame(minHeight: 64)
        .background(colors.canvas.opacity(0.56), in: RoundedRectangle(cornerRadius: 23, style: .continuous))
        .contentShape(Rectangle())
    }.buttonStyle(SvoiPressStyle()).accessibilityIdentifier("selected-server")
      .accessibilityLabel("\(name), \(subtitle)")
  }

  private var power: some View {
    let diameter: CGFloat = compact ? 122 : 172
    return Button {
      UIImpactFeedbackGenerator(style: .light).impactOccurred()
      Task { await model.toggleVPN() }
    } label: {
      ZStack {
        ConnectionDial(color: tint, online: online, busy: busy)
        VStack(spacing: compact ? 3 : 6) {
          if busy {
            ProgressView().tint(tint)
            Text(compact ? "Отмена" : transitionTitle).font(.caption2.weight(.medium))
            if !compact { Text("Отменить").font(.caption.weight(.semibold)) }
          } else {
            SvoiGlyph(switching ? "arrow.triangle.2.circlepath" : "power", size: online || switching ? (compact ? 20 : 25) : (compact ? 30 : 40))
            if switching {
              Text("Переключить").font(.caption.weight(.semibold))
            } else if online {
              if !compact { Text(vpn.status == .reasserting ? "Восстановление" : "Подключён")
                .font(.caption.weight(.medium)).foregroundStyle(SvoiPalette.text) }
              if let date = vpn.connectedSince {
                Text(date, style: .timer).font(.system(compact ? .caption : .headline, design: .rounded).bold().monospacedDigit())
                  .multilineTextAlignment(.center)
              }
            }
          }
        }.foregroundStyle(tint).frame(width: diameter * 0.68).lineLimit(1).minimumScaleFactor(0.65)
      }.frame(width: diameter, height: diameter).contentShape(Circle())
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.83), value: online)
    }.buttonStyle(SvoiPressStyle()).accessibilityIdentifier("vpn-toggle")
      .accessibilityLabel(busy ? "Отменить подключение" : switching ? "Переключить VPN на выбранный сервер" : vpn.active ? "Отключить VPN" : "Подключить VPN")
      .accessibilityValue(busy ? transitionTitle : vpn.title)
      .disabled(model.selected == nil && !vpn.active)
  }

  private var welcome: some View {
    VStack(alignment: .leading, spacing: 18) {
      SvoiGlyph("square.stack.3d.up", size: 30).foregroundStyle(accent)
        .frame(width: 62, height: 62).background(accent.opacity(0.13), in: Circle())
      Text("Первая подписка").font(.system(.title, design: .rounded).bold())
      Text("Добавьте ссылку от провайдера или выберите файл с настройками VPN.")
        .foregroundStyle(SvoiPalette.muted).fixedSize(horizontal: false, vertical: true)
      Button { add(false) } label: { SvoiLabel("Добавить подписку", systemImage: "plus") }
        .buttonStyle(SvoiPrimaryButton()).accessibilityIdentifier("welcome-import")
      Button { add(true) } label: { SvoiLabel("Вставить код SVOI", systemImage: "doc.on.clipboard") }
        .font(.subheadline.weight(.medium)).frame(maxWidth: .infinity, minHeight: 44)
    }.padding(22).background(colors.surface, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
      .padding(.vertical, 12)
  }
}

struct ConnectionDial: View {
  let color: Color
  let online: Bool
  let busy: Bool
  @Environment(\.svoiColors) private var colors

  var body: some View {
    ZStack {
      Canvas { context, size in
        let radius = min(size.width, size.height) / 2
        context.translateBy(x: size.width / 2, y: size.height / 2)
        for i in 0..<60 {
          let major = i.isMultiple(of: 5)
          var tick = Path()
          tick.move(to: CGPoint(x: 0, y: -radius))
          tick.addLine(to: CGPoint(x: 0, y: -radius * (major ? 0.91 : 0.956)))
          context.stroke(tick, with: .color(color.opacity(major ? 0.74 : 0.28)), lineWidth: major ? 1.7 : 1)
          context.rotate(by: .degrees(6))
        }
      }
      Circle().fill(colors.canvas.opacity(0.68))
        .overlay(Circle().fill(LinearGradient(colors: [color.opacity(0.12), .clear], startPoint: .top, endPoint: .bottom)))
        .overlay(Circle().strokeBorder(color.opacity(busy ? 0.36 : 0.94), lineWidth: online ? 3 : 1.7))
        .padding(online ? 10 : 13)
    }.accessibilityHidden(true)
  }
}
