import UIKit
import SwiftUI
import UniformTypeIdentifiers

struct ServerList: View {
  @Environment(\.svoiColors) private var colors
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  let onSelect: () -> Void
  let onImport: () -> Void
  var header: AnyView? = nil
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.svoiAccent) private var accent
  @Environment(\.sizeCategory) private var sizeCategory
  @AppStorage("mintConnection") private var mintConnection = true
  @FocusState private var searching: Bool
  @State private var search = ""
  @State private var draggingSource: String?
  @State private var batchSourceID: String?
  @State private var byLatency = false
  @State private var config: String?
  @State private var showingConfig = false
  @State private var batch: Task<Void, Never>?
  @State private var checkingAll = false
  @State private var checked = 0
  @State private var batchCount = 0
  @State private var batchGeneration = UUID()
  @State private var collapsed = Set<String>()
  @State private var foldedResults = Set<String>()
  @State private var inspecting: SvoiSource?
  @State private var removing: SvoiSource?
  @State private var confirmingRemoval = false

  private var filtered: [SvoiServer] {
    let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
    let matches = Set(model.sources.filter { !query.isEmpty && $0.name.localizedCaseInsensitiveContains(query) }.map(\.id))
    let result = model.servers.filter { query.isEmpty || matches.contains($0.subscriptionID) || "\($0.name) \($0.kind) \($0.detail)".localizedCaseInsensitiveContains(query) }
    return byLatency ? result.sorted { latency($0) < latency($1) } : result
  }

  var body: some View {
    ScrollView {
        LazyVStack(alignment: .leading, spacing: 6) {
          if let header = header { header.id("connection") }
          if !model.error.isEmpty { SvoiNotice(text: model.error, symbol: "exclamationmark.circle") }
          if !model.sources.isEmpty || !model.servers.isEmpty {
            subscriptionHeading.id("subscription-list")
          }
          if model.servers.isEmpty && model.sources.isEmpty && header == nil {
            SvoiCard {
              VStack(alignment: .leading, spacing: 16) {
                SvoiGlyph("square.stack.3d.up", size: 34).foregroundStyle(accent)
                Text("Здесь будут ваши серверы").font(.title2.bold())
                Text("Добавьте подписку или импортируйте профиль SVOI.").foregroundStyle(SvoiPalette.muted)
                Button("Добавить подписку", action: onImport).buttonStyle(SvoiPrimaryButton())
              }
            }
          } else if filtered.isEmpty && !search.isEmpty {
            VStack(spacing: 12) {
              SvoiGlyph("magnifyingglass", size: 28).foregroundStyle(SvoiPalette.muted)
              Text("Ничего не найдено").font(.headline)
              Button("Очистить поиск") { search = "" }.frame(minHeight: 44)
            }.frame(maxWidth: .infinity).padding(.vertical, 36)
          } else {
            if byLatency { ForEach(filtered) { row($0) } }
            else {
              let groups = Dictionary(grouping: filtered, by: \.subscriptionID)
              ForEach(model.sources) { source in
                let servers = groups[source.id] ?? []
                let expanded = !(search.isEmpty ? collapsed : foldedResults).contains(source.id)
                if search.isEmpty || !servers.isEmpty {
                  sourceHeader(source, expanded: expanded && !servers.isEmpty).padding(.top, 4)
                    .onDrop(of: [UTType.text], delegate: SubscriptionOrderDrop(model: model, target: source.id, dragging: $draggingSource))
                  if expanded {
                    ForEach(servers) { row($0, grouped: true, last: $0.id == servers.last?.id).padding(.top, -4) }
                  }
                }
              }
              let ungrouped = filtered.filter { server in !model.sources.contains { $0.id == server.subscriptionID } }
              if !ungrouped.isEmpty {
                SvoiSectionTitle(title: "Конфигурации").padding(.top, 12)
                ForEach(ungrouped) { row($0) }
              }
            }
          }
        }.padding(.horizontal, 14).padding(.bottom, 36).frame(maxWidth: 600).frame(maxWidth: .infinity)
      }.scrollDismissesKeyboard(.interactively)
        .refreshable { await model.refreshSubscriptions() }
      .background(colors.canvas)
      .safeAreaInset(edge: .bottom, spacing: 0) { if checkingAll { probeBar } }
      .sheet(item: $inspecting) { source in
        SubscriptionInfo(source: source)
      }
      .sheet(isPresented: $showingConfig) {
        NavigationStack {
          ScrollView { Text(config ?? "Готовим конфигурацию…").font(.system(.footnote, design: .monospaced)).textSelection(.enabled).padding(20) }
            .background(colors.canvas).navigationTitle("Конфигурация").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { showingConfig = false } } }
        }
      }
      .onDisappear { cancelBatch() }
      .onChange(of: scenePhase) { if $0 != .active { cancelBatch() } }
      .onAppear { restoreCollapsed() }
      .onChange(of: search) { _ in foldedResults.removeAll() }
      .onChange(of: collapsed) { value in
        UserDefaults.standard.set(value.sorted(), forKey: "collapsedSubscriptions:\(model.profileID)")
      }
      .onChange(of: model.profileID) { _ in cancelBatch(); restoreCollapsed(); inspecting = nil; removing = nil; draggingSource = nil }
      .onChange(of: vpn.active) { if $0 { cancelBatch() } }
      .onChange(of: model.preparingVPN) { if $0 { cancelBatch() } }
      .alert("Удалить подписку?", isPresented: $confirmingRemoval) {
        Button("Удалить подписку", role: .destructive) {
          guard let source = removing else { return }
          cancelBatch()
          Task { await model.removeSubscription(source); removing = nil }
        }
        Button("Отмена", role: .cancel) { removing = nil }
      } message: {
        Text("Подписка «\(removing?.name ?? "")» и её серверы будут удалены из текущего профиля. Если через неё работает VPN, он будет отключён. У провайдера подписка останется.")
      }
  }

  private var subscriptionHeading: some View {
    VStack(alignment: .leading, spacing: 4) {
      if sizeCategory.isAccessibilityCategory { searchField }
      HStack(spacing: 4) {
        if sizeCategory.isAccessibilityCategory { Spacer(minLength: 0) }
        else { searchField.padding(.trailing, 4) }
        subscriptionControls
      }
    }
  }

  private var searchField: some View {
    HStack(spacing: 8) {
      SvoiGlyph("magnifyingglass", size: 16).foregroundStyle(SvoiPalette.muted)
      TextField("Поиск", text: $search).textInputAutocapitalization(.never).autocorrectionDisabled()
        .focused($searching).submitLabel(.search).accessibilityLabel("Сервер, протокол или подписка")
        .accessibilityIdentifier("server-search")
      if !search.isEmpty { SvoiIconButton(symbol: "xmark.circle.fill", label: "Очистить поиск") { search = "" } }
    }.padding(.leading, 14).padding(.trailing, search.isEmpty ? 12 : 0).frame(minHeight: 44)
      .background(colors.surface, in: Capsule())
  }

  @ViewBuilder private var subscriptionControls: some View {
    Button { checkingAll ? cancelBatch() : startBatch() } label: {
      SvoiLabel(checkingAll ? "Стоп" : "Пинг", systemImage: checkingAll ? "stop.circle" : "waveform.path.ecg")
        .font(.footnote.weight(.medium)).frame(minHeight: 44)
    }.disabled(vpn.busy || vpn.active || model.preparingVPN || filtered.isEmpty)
      .accessibilityLabel(checkingAll ? "Остановить проверку задержки" : "Проверить задержку серверов")
      .accessibilityIdentifier("servers-probe")
    Menu {
      Button(byLatency ? "Порядок из подписки" : "Сортировать по задержке") { byLatency.toggle() }
      if !byLatency && !model.sources.isEmpty {
        let ids = Set(model.sources.map(\.id))
        let allFolded = ids.isSubset(of: search.isEmpty ? collapsed : foldedResults)
        Button(allFolded ? "Развернуть все подписки" : "Свернуть все подписки") {
          if search.isEmpty { collapsed = allFolded ? [] : ids }
          else { foldedResults = allFolded ? [] : ids }
        }.accessibilityIdentifier("subscriptions-collapse-all")
      }
    } label: {
      SvoiGlyph("ellipsis", size: 18).frame(width: 44, height: 44).contentShape(Rectangle())
    }.accessibilityLabel("Сортировка и подписки")
  }

  private var probeBar: some View {
    VStack(alignment: .leading, spacing: 10) {
      if vpn.active { Text("Для сравнения серверов сначала отключите VPN.").font(.footnote).foregroundStyle(SvoiPalette.muted) }
      if checkingAll { ProgressView(value: Double(checked), total: Double(max(1, batchCount))).tint(accent) }
      HStack {
        Text(checkingAll ? "\(checked) из \(batchCount)" : "Через профиль · GET").font(.caption).foregroundStyle(SvoiPalette.muted)
        Spacer(minLength: 8)
        Button { checkingAll ? cancelBatch() : startBatch() } label: {
          SvoiLabel(checkingAll ? "Остановить" : "Проверить задержку", systemImage: checkingAll ? "stop.circle" : "waveform.path.ecg")
            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
        }.disabled(vpn.busy || vpn.active || filtered.isEmpty)
      }
    }.padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 4).background(colors.canvas)
      .overlay(alignment: .top) { Rectangle().fill(colors.line).frame(height: 1) }
  }

  private func row(_ server: SvoiServer, grouped: Bool = false, last: Bool = true) -> some View {
    let selected = server.id == model.selectedID
    let active = vpn.connected && server.id == vpn.serverID
    let tint = active && mintConnection ? SvoiPalette.mint : accent
    return HStack(spacing: 0) {
      Button {
        searching = false
        model.selectedID = server.id
        onSelect()
      } label: {
        HStack(spacing: 10) {
          ServerFlag(name: server.name, size: 36)
          VStack(alignment: .leading, spacing: 4) {
            Text(displayServerName(server.name)).font(.subheadline.weight(.semibold))
              .foregroundStyle(active || selected ? tint : SvoiPalette.text).multilineTextAlignment(.leading)
              .lineLimit(sizeCategory.isAccessibilityCategory ? nil : 2)
            Text(server.routeLabel)
              .font(.caption).foregroundStyle(SvoiPalette.muted)
              .multilineTextAlignment(.leading).lineLimit(sizeCategory.isAccessibilityCategory ? nil : 2)
          }.frame(maxWidth: .infinity, alignment: .leading)
          if active || selected {
            SvoiGlyph(active ? "power" : "checkmark.circle.fill", size: 17).foregroundStyle(tint)
              .dynamicTypeSize(...DynamicTypeSize.xLarge)
          }
        }.padding(.leading, 12).padding(.vertical, 8).frame(minHeight: 60).contentShape(Rectangle())
      }.buttonStyle(SvoiPressStyle()).accessibilityIdentifier("server-\(server.id)")
        .accessibilityAddTraits(selected ? .isSelected : []).accessibilityValue(active ? "Подключён" : "")
      Button { Task { await model.probe(server) } } label: {
        Group {
          if model.checking.contains(server.id) { ProgressView().controlSize(.small) }
          else if let result = model.latencies[server.id] { Text(result).font(.caption).monospacedDigit() }
          else { SvoiGlyph("waveform.path.ecg", size: 18) }
        }.frame(minWidth: 44, minHeight: 44)
      }.buttonStyle(SvoiPressStyle()).foregroundStyle(SvoiPalette.muted)
        .disabled(model.checking.contains(server.id) || checkingAll || vpn.busy || vpn.active || model.preparingVPN)
        .accessibilityLabel("Проверить задержку \(displayServerName(server.name))")
        .accessibilityIdentifier("server-probe-\(server.id)")
      Menu {
        Button { showConfig(server) } label: { SvoiLabel("Конфигурация", systemImage: "curlybraces") }
        Button { Task { await model.probe(server) } } label: { SvoiLabel("Проверить задержку", systemImage: "waveform.path.ecg") }
          .disabled(vpn.active || vpn.busy || model.checking.count >= 2)
      } label: {
        SvoiGlyph("ellipsis", size: 18).frame(width: 44, height: 54).contentShape(Rectangle()).foregroundStyle(SvoiPalette.muted)
      }.accessibilityLabel("Действия: \(displayServerName(server.name))")
    }.background(tint.opacity(active ? 0.16 : selected ? 0.11 : 0))
      .background(colors.surface.opacity(active || selected ? 1 : 0.74))
      .clipShape(SubscriptionCorners(top: !grouped, bottom: last))
  }

  private func sourceHeader(_ source: SvoiSource, expanded: Bool) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      if sizeCategory.isAccessibilityCategory {
        HStack(spacing: 0) { sourceToggle(source); reorderHandle(source) }
        sourceActions(source)
      } else {
        HStack(spacing: 0) {
          sourceToggle(source)
          sourceActions(source).fixedSize(horizontal: true, vertical: false)
        }
      }
      if source.traffic != nil || source.expires != nil || source.announcement != nil {
        Button { inspecting = source } label: {
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
              SvoiGlyph("info.circle", size: 14).foregroundStyle(SvoiPalette.muted)
              ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                  trafficText(source).fixedSize()
                  Spacer(minLength: 0)
                  expiration(source).fixedSize()
                }
                VStack(alignment: .leading, spacing: 4) {
                  trafficText(source)
                  expiration(source)
                }
              }
            }
            if let progress = source.usage { ProgressView(value: progress).tint(accent) }
          }.font(.caption.monospacedDigit()).foregroundStyle(SvoiPalette.muted)
            .padding(.horizontal, 10).padding(.top, 1).padding(.bottom, 11)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).contentShape(Rectangle())
        }.buttonStyle(SvoiPressStyle()).accessibilityIdentifier("subscription-info-\(source.id)")
          .accessibilityHint("Сведения о подписке и сообщение провайдера")
      }
    }.padding(.horizontal, 6).padding(.top, 3)
      .background(colors.surface, in: SubscriptionCorners(top: true, bottom: !expanded))
  }

  @ViewBuilder private func trafficText(_ source: SvoiSource) -> some View {
    if let traffic = source.traffic { Text(traffic) }
    else if source.announcement != nil { Text("Сообщение провайдера") }
  }

  @ViewBuilder private func expiration(_ source: SvoiSource) -> some View {
    if let expires = source.expires { Text("До \(expires)") }
  }

  private func sourceToggle(_ source: SvoiSource) -> some View {
    let closed = (search.isEmpty ? collapsed : foldedResults).contains(source.id)
    return Button {
      if search.isEmpty {
        if closed { collapsed.remove(source.id) }
        else { collapsed.insert(source.id) }
      } else {
        if closed { foldedResults.remove(source.id) }
        else { foldedResults.insert(source.id) }
      }
    } label: {
      HStack(spacing: 6) {
        SvoiGlyph("chevron.down", size: 12).rotationEffect(.degrees(closed ? -90 : 0)).foregroundStyle(SvoiPalette.muted)
        Text(source.name).font(.headline).lineLimit(sizeCategory.isAccessibilityCategory ? nil : 2).multilineTextAlignment(.leading).foregroundStyle(SvoiPalette.text)
        Text("\(source.count)").font(.caption.weight(.medium)).foregroundStyle(SvoiPalette.muted).padding(.horizontal, 6).padding(.vertical, 2).background(colors.inset, in: Capsule()).fixedSize()
        Spacer(minLength: 0)
      }.padding(.leading, 9).frame(minHeight: 44).contentShape(Rectangle())
    }.buttonStyle(SvoiPressStyle()).accessibilityIdentifier("subscription-toggle-\(source.id)")
      .accessibilityLabel("\(closed ? "Развернуть" : "Свернуть") подписку \(source.name)")
      .accessibilityValue(closed ? "Свёрнута" : "Развёрнута")
      .onDrag {
        draggingSource = source.id
        return NSItemProvider(object: source.name as NSString)
      }
  }

  @ViewBuilder private func reorderHandle(_ source: SvoiSource) -> some View {
    if model.sources.count > 1 {
      SvoiGlyph("arrow.up.arrow.down", size: 15).foregroundStyle(SvoiPalette.muted)
        .frame(width: 44, height: 44).contentShape(Rectangle())
        .onDrag { draggingSource = source.id; return NSItemProvider(object: source.name as NSString) }
        .accessibilityLabel("Перетащить подписку \(source.name)")
    }
  }

  private func sourceActions(_ source: SvoiSource) -> some View {
    HStack(spacing: 0) {
      Button {
        if checkingAll && batchSourceID == source.id { cancelBatch() }
        else { startBatch(sourceID: source.id) }
      } label: {
        SvoiGlyph(checkingAll && batchSourceID == source.id ? "stop.circle" : "waveform.path.ecg", size: 18)
          .frame(width: 44, height: 44).contentShape(Rectangle())
      }.disabled(vpn.busy || vpn.active || model.preparingVPN || (checkingAll && batchSourceID != source.id) || !model.servers.contains(where: { $0.subscriptionID == source.id }))
        .accessibilityLabel("Проверить задержку подписки \(source.name)")
        .accessibilityIdentifier("subscription-probe-\(source.id)")
      if source.remote {
        SvoiIconButton(symbol: "arrow.clockwise", label: "Обновить \(source.name)") {
          Task { await model.refreshSubscription(source) }
        }.disabled(model.working)
      }
      Menu {
        Button("О подписке") { inspecting = source }.accessibilityIdentifier("subscription-details-\(source.id)")
        if model.sources.count > 1, let i = model.sources.firstIndex(where: { $0.id == source.id }) {
          Button("Выше") { model.moveSubscription(source.id, before: model.sources[i - 1].id) }.disabled(i == 0)
          Button("Ниже") { model.moveSubscription(source.id, before: model.sources[i + 1].id, after: true) }.disabled(i + 1 == model.sources.count)
        }
        if let text = source.metadata["supportUrl"] as? String, let url = URL(string: text), ["https", "tg"].contains(url.scheme?.lowercased() ?? "") {
          Link("Поддержка", destination: url)
        }
        Button("Удалить подписку", role: .destructive) { removing = source; confirmingRemoval = true }
          .disabled(model.working || vpn.busy || model.preparingVPN)
          .accessibilityIdentifier("subscription-delete-\(source.id)")
      } label: { SvoiGlyph("ellipsis", size: 18).frame(width: 44, height: 44).contentShape(Rectangle()) }
        .accessibilityLabel("Действия с подпиской \(source.name)")
        .accessibilityIdentifier("subscription-actions-\(source.id)")
    }
  }

  private func latency(_ server: SvoiServer) -> Int {
    Int((model.latencies[server.id] ?? "").split(separator: " ").first ?? "") ?? Int.max
  }

  private func showConfig(_ server: SvoiServer) {
    config = nil
    showingConfig = true
    Task {
      do { config = try await model.configuration(server) }
      catch { config = error.localizedDescription }
    }
  }

  private func startBatch(sourceID: String? = nil) {
    cancelBatch()
    let servers = sourceID.map { id in model.servers.filter { $0.subscriptionID == id } } ?? filtered
    guard !servers.isEmpty, !vpn.busy, !vpn.active, !model.preparingVPN else { return }
    batchSourceID = sourceID
    checked = 0
    batchCount = servers.count
    checkingAll = true
    let generation = UUID()
    batchGeneration = generation
    batch = Task {
      defer { if batchGeneration == generation { checkingAll = false; batch = nil; batchSourceID = nil } }
      for index in stride(from: 0, to: servers.count, by: 2) {
        if Task.isCancelled || batchGeneration != generation { break }
        async let first: Void = model.probe(servers[index])
        async let second: Void = index + 1 < servers.count ? model.probe(servers[index + 1]) : ()
        _ = await (first, second)
        if !Task.isCancelled && batchGeneration == generation { checked = min(index + 2, servers.count) }
      }
    }
  }

  private func restoreCollapsed() {
    let saved = Set(UserDefaults.standard.stringArray(forKey: "collapsedSubscriptions:\(model.profileID)") ?? [])
    if saved != collapsed { collapsed = saved }
  }

  private func cancelBatch() {
    if let current = batch {
      batchGeneration = UUID()
      current.cancel()
      batch = nil
      checkingAll = false
      batchSourceID = nil
    }
    model.cancelProbes()
  }
}

private struct SubscriptionOrderDrop: DropDelegate {
  let model: SvoiModel
  let target: String
  @Binding var dragging: String?

  func validateDrop(info: DropInfo) -> Bool { dragging != nil && dragging != target }
  func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
  func performDrop(info: DropInfo) -> Bool {
    guard let id = dragging else { return false }
    Task { @MainActor in
      guard let sourceIndex = model.sources.firstIndex(where: { $0.id == id }),
            let targetIndex = model.sources.firstIndex(where: { $0.id == target }) else { return }
      model.moveSubscription(id, before: target, after: sourceIndex < targetIndex)
    }
    dragging = nil
    return true
  }
}

private struct SubscriptionCorners: Shape {
  let top: Bool
  let bottom: Bool

  func path(in rect: CGRect) -> Path {
    var corners: UIRectCorner = []
    if top { corners.formUnion([.topLeft, .topRight]) }
    if bottom { corners.formUnion([.bottomLeft, .bottomRight]) }
    return Path(UIBezierPath(roundedRect: rect, byRoundingCorners: corners,
                             cornerRadii: CGSize(width: 22, height: 22)).cgPath)
  }
}

private struct SubscriptionInfo: View {
  let source: SvoiSource
  @Environment(\.dismiss) private var dismiss
  @Environment(\.svoiColors) private var colors
  @Environment(\.svoiAccent) private var accent

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          Text(source.name).font(.system(.title2, design: .rounded).bold()).textSelection(.enabled)
          SvoiCard {
            VStack(alignment: .leading, spacing: 12) {
              LabeledContent("Серверы", value: String(source.count))
              if let traffic = source.traffic { LabeledContent("Трафик", value: traffic) }
              if let expires = source.expires { LabeledContent("Действует до", value: expires) }
              if let date = source.refreshed { LabeledContent("Обновлено", value: date) }
              if let hours = source.metadata["updateHours"] as? Int, hours > 0 {
                LabeledContent("Интервал обновления", value: "\(hours) ч")
              }
            }.font(.subheadline)
          }
          if let message = source.announcement {
            SvoiSectionTitle(title: "Сообщение провайдера")
            Text(verbatim: message).font(.body).fixedSize(horizontal: false, vertical: true)
              .textSelection(.enabled).accessibilityIdentifier("provider-announcement")
          }
          if let link = source.metadata["supportUrl"] as? String, let url = URL(string: link),
             ["https", "tg"].contains(url.scheme?.lowercased() ?? "") {
            Link("Поддержка провайдера", destination: url).foregroundStyle(accent).frame(minHeight: 44)
          }
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
      }.background(colors.canvas).navigationTitle("О подписке").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } } }
    }.presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
  }
}
