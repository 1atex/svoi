<p align="center"><a href="README.md">Русский</a> · <b>English</b></p>

<p align="center">
  <picture>
    <source media="(max-width: 600px) and (prefers-reduced-motion: reduce)" srcset="docs/assets/readme/mobile-en-still.svg">
    <source media="(max-width: 600px)" srcset="docs/assets/readme/mobile-en.svg">
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/assets/readme/hero-en-still.svg">
    <img src="docs/assets/readme/hero-en.svg" width="97%" alt="SVOI — On your own terms.">
  </picture><br>
  <a href="https://svoi.space/en/?utm_source=github&utm_medium=readme&utm_campaign=cores_family#download"><picture><source media="(max-width: 600px)" srcset="docs/assets/readme/download-en-sm.svg"><img src="docs/assets/readme/download-en.svg" width="38%" alt="Download SVOI"></picture></a>
  <a href="https://svoi.space/changelog/"><picture><source media="(max-width: 600px)" srcset="docs/assets/readme/updates-en-sm.svg"><img src="docs/assets/readme/updates-en.svg" width="31%" alt="Changelog"></picture></a>
  <a href="https://t.me/SVOI_client"><picture><source media="(max-width: 600px)" srcset="docs/assets/readme/telegram-sm.svg"><img src="docs/assets/readme/telegram.svg" width="26%" alt="Telegram"></picture></a>
</p>

<p align="center">
  <strong>SVOI is an open-source VPN client.</strong> Bring your own subscription link or server configuration.<br>
  The interface is in Russian. All five platforms have pre-release builds.
</p>

<p align="center">
  <a href="#choose-a-build">Builds</a> ·
  <a href="#one-link-three-windows-cores">Windows</a> ·
  <a href="#mobile">Mobile</a> ·
  <a href="#set-up-a-family-computer">Family</a> ·
  <a href="https://github.com/1atex/svoi/issues">Issues</a>
</p>

![SVOI on Windows showing a sample subscription and the connection settings](docs/assets/connection-rc5.png)

<sub>Windows 0.7.1 RC5 · Classic theme · Sample subscription and servers</sub>

## Choose a build

| Platform | Installation |
| --- | --- |
| Windows 10/11 x64 | Installer or portable ZIP. Extract the whole ZIP. TUN needs administrator privileges. |
| Android 8+ | Use the ARM64 APK on most phones. The widget and Quick Settings tile give quick access to the VPN. |
| Linux x64 | Ubuntu 22.04+ DEB or a tar archive. See [TUN setup](docs/LINUX.md). |
| macOS | Apple Silicon DMG. System and local proxies only. The current build is not notarized. |
| iOS 16+ | Unsigned IPA. Sign both the app and PacketTunnel with compatible Network Extension profiles. [Signing instructions](https://github.com/1atex/svoi/blob/ios-v0.1.0-preview.10/docs/IOS.md). |

[Current packages and release notes](https://svoi.space/en/#download) · [GitHub Releases](https://github.com/1atex/svoi/releases)

## One link, three Windows cores

A provider may return an Xray profile, sing-box JSON or Mihomo YAML for the same subscription URL. Those responses can have different server lists and routing rules. SVOI requests the variants during refresh and keeps them separate. You can change cores without pasting the link again.

<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="docs/assets/readme/cores-en-still.svg">
  <img src="docs/assets/readme/cores-en.svg" alt="One subscription link in SVOI with three possible Windows cores" width="100%">
</picture>

1. Select **Добавить подписку** (Add subscription) and paste your link.
2. Open **Параметры подключения** (Connection settings) → **Ядро подключения** (Core) and choose Xray, sing-box or Mihomo.
3. Pick an available server. Use the pulse icon to check latency for a server or a subscription, then use the power button to connect.

If a provider only offers one format, some choices may be unavailable. To investigate a discrepancy, use Dev Mode to test the list through Xray, inspect the connection JSON or compare a host’s address history.

[Subscription handling](backend/subscription_variants.go) · [Go tests](backend/subscription_variants_test.go)

## [Windows 0.7.1 RC6](https://github.com/1atex/svoi/releases/tag/v0.7.1-rc.6)

Download the [x64 installer](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.6/SVOI-0.7.1-rc.6-windows-x64-setup.exe) or [portable ZIP](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.6/SVOI-0.7.1-rc.6-windows-x64.zip). SVOI accepts Mihomo YAML files, WireGuard links and AnyTLS links. For AnyTLS, select sing-box or Mihomo. Large link lists keep the first 5,000 unique servers.

Select **Проверить задержку** to test the list. SVOI sends up to two GET requests through each profile, keeps the faster successful result and retries unresponsive servers once. Hover over a result to see the individual timings. The list sorts by latency after a batch check. Choose **Только с ответом** to hide servers without a result. The separate TCP test measures endpoint reachability only.

## Set up a family computer

If your provider allows sharing, you can move a configured profile between Windows devices with **Профили и перенос** (Profiles and transfer).

- On the first computer, select **Поделиться профилем** (Share profile).
- On the other computer, choose **Получить профиль** (Receive profile) and review the contents before importing.

> [!IMPORTANT]
> The code or file can contain subscription URLs, device settings and server credentials. Treat it as a secret. The second computer receives a copy. Later edits to the profile must be transferred again. Your provider's device and connection limits still apply.

## Mobile

| Android · Preview 15 | iPhone · Preview 10 |
| --- | --- |
| <img src="docs/assets/android15-home.png" width="270" alt="Android connection screen"> | <img src="docs/assets/ios10-connection.png" width="270" alt="iPhone connection screen"> |
| [Server list](docs/assets/android15-servers.png) | [Tools](docs/assets/ios10-tools.png) |

[More mobile screenshots](https://svoi.space/en/#mobile)

## Contributing

When reporting a problem, include your OS, SVOI version, core and a minimal reproduction with dummy data. Remove subscription links, profile codes, keys and device identifiers from screenshots and logs.

[Contributing guide](CONTRIBUTING.md) · [Security reports](SECURITY.md) · [Architecture](docs/ARCHITECTURE.md)

SVOI's own code is distributed under the [MIT license](LICENSE). Third-party components retain their respective licenses.
