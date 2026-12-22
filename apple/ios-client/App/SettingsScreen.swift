import SwiftUI
import UIKit

struct SettingsScreen: View {
  @Environment(\.svoiColors) private var colors
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  let onImport: () -> Void
  @Environment(\.svoiAccent) private var accent

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 18) {
        SvoiCard {
          VStack(spacing: 8) {
            NavigationLink {
              ProfileScreen(model: model, vpn: vpn, onImport: onImport).navigationTitle("Общий профиль")
            } label: {
              destination("Общий профиль", icon: "person.2")
            }.accessibilityIdentifier("settings-profile")
            Divider().overlay(colors.line)
            NavigationLink {
              AppearanceSettings()
            } label: {
              destination("Оформление", icon: "paintpalette")
            }.accessibilityIdentifier("settings-appearance")
          }
        }
        SvoiSectionTitle(title: "Подписки")
        SvoiCard {
          VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: Binding(get: { model.autoRefresh }, set: { enabled in Task { await model.setAutoRefresh(enabled) } })) {
              SvoiLabel("Обновлять при запуске", systemImage: "arrow.triangle.2.circlepath")
            }.disabled(model.working)
            Divider().overlay(colors.line)
            Button { Task { await model.refreshSubscriptions() } } label: {
              HStack {
                SvoiLabel("Обновить подписки", systemImage: "arrow.clockwise")
                Spacer()
                if model.working { ProgressView() }
              }.frame(minHeight: 44).contentShape(Rectangle())
            }.disabled(model.working)
            Text("При запуске обновляются только подписки. VPN включается вручную.")
              .font(.footnote).foregroundStyle(SvoiPalette.muted)
          }
        }
        if !model.error.isEmpty { SvoiNotice(text: model.error) }
        SvoiSectionTitle(title: "О приложении")
        SvoiCard {
          VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
              SvoiBrandMark(size: 48)
              VStack(alignment: .leading, spacing: 5) {
                Text("SVOI для iPhone").font(.headline)
                Text("Версия \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0") · сборка \(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—")")
                  .font(.caption).foregroundStyle(SvoiPalette.muted)
              }
            }
            IOSUpdateCheck()
            Text("Удерживайте значок SVOI для управления VPN. Чтобы добавить виджет, выберите «Команды» и назначьте действие SVOI. При запуске откроется приложение.")
              .font(.footnote).foregroundStyle(SvoiPalette.muted)
            Divider().overlay(colors.line)
            Button { openTelegram(model) } label: { SvoiLabel("Новости и обсуждения", systemImage: "paperplane") }.frame(minHeight: 44)
            Link(destination: URL(string: "https://svoi.space/")!) { SvoiLabel("Сайт SVOI", systemImage: "globe") }.frame(minHeight: 44)
            Link(destination: URL(string: "https://github.com/1atex/svoi")!) { SvoiLabel("Исходный код", systemImage: "chevron.left.forwardslash.chevron.right") }.frame(minHeight: 44)
          }
        }
      }.padding(20).frame(maxWidth: 560).frame(maxWidth: .infinity)
    }.background(colors.canvas)
  }

  private func destination(_ title: String, icon: String) -> some View {
    HStack(spacing: 14) {
      SvoiGlyph(icon, size: 22).foregroundStyle(accent)
      Text(title).multilineTextAlignment(.leading).foregroundStyle(SvoiPalette.text)
      Spacer(minLength: 0)
      SvoiGlyph("chevron.right", size: 12).foregroundStyle(SvoiPalette.muted)
    }.frame(minHeight: 48).contentShape(Rectangle())
  }
}

private struct AppearanceSettings: View {
  @Environment(\.svoiColors) private var colors
  @AppStorage("uiIconStyle") private var iconStyle = "outline"
  @AppStorage("appearance") private var appearance = "amber"
  @AppStorage("colorScheme") private var colorScheme = "dark"
  @Environment(\.svoiAccent) private var accent
  @Environment(\.sizeCategory) private var sizeCategory
  private let themes = [("amber", "SVOI"), ("blue", "Лунная"), ("green", "Лесная")]

  var body: some View {
    Form {
      Section {
        Picker("Тема приложения", selection: $colorScheme) {
          Text("Графит").tag("dark")
          Text("AMOLED").tag("amoled")
        }.pickerStyle(.segmented).accessibilityIdentifier("theme-mode")
        Text(colorScheme == "amoled" ? "Чистый чёрный фон, тёмные карточки и мягкий контраст текста." : "Тёмный графитовый фон SVOI.")
          .font(.footnote).foregroundStyle(SvoiPalette.muted)
      } header: { Text("Тема") }.listRowBackground(colors.surface)
      Section {
        Picker("Иконки интерфейса", selection: $iconStyle) {
          Text("Контурные").tag("outline")
          Text("Двухцветные").tag("duotone")
        }.pickerStyle(.segmented).accessibilityIdentifier("icon-style")
        HStack(spacing: 24) {
          ForEach(["shield.lefthalf.filled", "point.3.connected.trianglepath.dotted", "speedometer", "slider.horizontal.3"], id: \.self) { symbol in
            SvoiGlyph(symbol, size: 26).foregroundStyle(accent)
          }
        }.padding(.vertical, 8).frame(maxWidth: .infinity).accessibilityHidden(true)
        Text("Стиль меняется на всех экранах. Цвет берётся из выбранной темы.")
          .font(.footnote).foregroundStyle(SvoiPalette.muted)
      } header: { Text("Иконки") }.listRowBackground(colors.surface)
      Section {
        VStack(alignment: .leading, spacing: 16) {
          Text("Ваш SVOI").font(.title3.bold())
          Text("Выберите акцент, который нравится вам.").font(.footnote).foregroundStyle(SvoiPalette.muted)
          LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeCategory.isAccessibilityCategory ? 180 : 85))], spacing: 12) {
            ForEach(themes, id: \.0) { key, title in
              Button { appearance = key } label: {
                VStack(spacing: 12) {
                  RoundedRectangle(cornerRadius: 12).fill(SvoiPalette.accent(key)).frame(height: 40)
                    .overlay(SvoiGlyph( "power").foregroundStyle(colors.canvas))
                  HStack(spacing: 4) {
                    Text(title).font(.footnote.weight(.medium))
                    if appearance == key { SvoiGlyph("checkmark.circle.fill", size: 12) }
                  }.foregroundStyle(appearance == key ? accent : SvoiPalette.muted)
                }.padding(10).background(colors.inset, in: RoundedRectangle(cornerRadius: 16))
                  .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(appearance == key ? accent : .clear))
              }.buttonStyle(SvoiPressStyle()).accessibilityLabel("Тема \(title)")
                .accessibilityAddTraits(appearance == key ? .isSelected : [])
            }
          }
        }.padding(.vertical, 6)
      } header: { Text("Оформление") }
      .listRowBackground(colors.surface)

    }.scrollContentBackground(.hidden).background(colors.canvas).navigationTitle("Оформление")
  }
}

struct ProfileScreen: View {
  @Environment(\.svoiColors) private var colors
  @ObservedObject var model: SvoiModel
  @ObservedObject var vpn: VPNController
  let onImport: () -> Void
  @Environment(\.svoiAccent) private var accent
  @State private var pending: SavedProfile?
  @State private var confirming = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        SvoiCard {
          VStack(alignment: .leading, spacing: 18) {
            SvoiGlyph("person.2.fill", size: 30).foregroundStyle(accent)
              .frame(width: 64, height: 64).background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 20))
            Text("Свои — рядом.").font(.title.bold())
            Text("Передавайте подписки и параметры профиля другим устройствам одним кодом SVOI.")
              .font(.body).foregroundStyle(SvoiPalette.muted)
            ShareProfileButton(model: model).buttonStyle(SvoiPrimaryButton())
            Button(action: onImport) { SvoiLabel("Импортировать код профиля", systemImage: "square.and.arrow.down") }
              .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 44)
          }
        }
        SvoiSectionTitle(title: "Ваши профили")
        SvoiCard {
          VStack(spacing: 6) {
            ForEach(model.profiles) { profile in
              Button {
                guard profile.id != model.profileID else { return }
                if vpn.active { pending = profile; confirming = true }
                else { Task { await model.switchProfile(profile) } }
              } label: {
                HStack(spacing: 14) {
                  SvoiGlyph("person.crop.circle", size: 22).foregroundStyle(accent)
                  VStack(alignment: .leading, spacing: 5) {
                    Text(profile.name).font(.headline).foregroundStyle(SvoiPalette.text)
                    Text(profile.id == model.profileID ? "Активный профиль" : "Нажмите, чтобы переключиться").font(.caption).foregroundStyle(SvoiPalette.muted)
                  }
                  Spacer(minLength: 4)
                  if profile.id == model.profileID { SvoiGlyph( "checkmark.circle.fill").foregroundStyle(accent) }
                }.padding(.vertical, 10).contentShape(Rectangle())
              }.buttonStyle(SvoiPressStyle()).disabled(model.working || vpn.busy)
            }
            Divider().overlay(colors.line)
            NavigationLink { IdentitySettings(model: model) } label: {
              SvoiLabel("HWID и данные устройства", systemImage: "fingerprint").font(.subheadline).frame(minHeight: 48)
            }
          }
        }
        if !model.error.isEmpty { SvoiNotice(text: model.error, symbol: "exclamationmark.circle") }
      }.padding(20).frame(maxWidth: 560).frame(maxWidth: .infinity)
    }.background(colors.canvas)
      .confirmationDialog("Сменить профиль? Текущее VPN-соединение будет отключено.", isPresented: $confirming, titleVisibility: .visible) {
        Button("Сменить профиль") { if let profile = pending { Task { await model.switchProfile(profile) } } }
        Button("Отмена", role: .cancel) { pending = nil }
      }
  }
}

func openTelegram(_ model: SvoiModel) {
  UIApplication.shared.open(URL(string: "tg://resolve?domain=SVOI_client")!) { opened in
    if !opened { model.error = "Telegram не установлен или не открылся. Наш канал: @SVOI_client" }
  }
}

private struct IOSUpdateCheck: View {
  @State private var checking = false
  @State private var message = ""

  var body: some View {
    Button {
      checking = true
      Task {
        defer { checking = false }
        do {
          let url = URL(string: "https://svoi.space/updates.json")!
          let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8)
          let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
          guard response.url == url, (response as? HTTPURLResponse)?.statusCode == 200, data.count <= 131072,
                let feed = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                feed["schema"] as? Int == 1, feed["repository"] as? String == "1atex/svoi",
                let date = ISO8601DateFormatter().date(from: feed["generatedAt"] as? String ?? ""),
                (-7200...600).contains(date.timeIntervalSinceNow),
                let version = (feed["ios"] as? [String: String])?["version"],
                version.range(of: #"^\d+\.\d+\.\d+-preview\.\d+$"#, options: .regularExpression) != nil,
                let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String,
                let base = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String else { throw URLError(.badServerResponse) }
          message = version.compare("\(base)-preview.\(build)", options: .numeric) == .orderedDescending
            ? "Доступна \(version). Подпишите IPA и установите вручную." : "Установлена актуальная версия"
        } catch { message = "Не удалось проверить версию. Откройте страницу загрузки." }
      }
    } label: {
      HStack {
        SvoiLabel("Проверить обновления", systemImage: "arrow.clockwise")
        Spacer()
        if checking { ProgressView() }
      }.frame(minHeight: 36)
    }.disabled(checking)
    if !message.isEmpty {
      Text(message).font(.footnote).foregroundStyle(SvoiPalette.muted)
      Link("Загрузки SVOI", destination: URL(string: "https://svoi.space/#download")!)
    }
  }
}
