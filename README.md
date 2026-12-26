<p align="center"><a href="README.en.md"><b>English</b></a> · Русский</p>

<p align="center">
  <img src="docs/assets/hero.png" alt="SVOI — На своих условиях. VPN-клиент для Windows" width="100%">
</p>

<p align="center">
  <a href="https://github.com/1atex/svoi/releases/tag/v0.7.1-rc.5"><img src="https://img.shields.io/badge/release-0.7.1--rc.5-e7b96a?style=flat-square&labelColor=19191e" alt="Последний релиз"></a>
  <img src="https://img.shields.io/badge/Windows-x64-e7b96a?style=flat-square&labelColor=19191e" alt="Windows x64">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-e7b96a?style=flat-square&labelColor=19191e" alt="Лицензия MIT"></a>
  <img src="https://img.shields.io/badge/Flutter-Dart-e7b96a?style=flat-square&labelColor=19191e" alt="Flutter">
  <img src="https://img.shields.io/badge/Go-Xray-e7b96a?style=flat-square&labelColor=19191e" alt="Go и Xray">
</p>

<p align="center">
  <b>SVOI · VPN-клиент с открытым исходным кодом</b><br>
  Windows, Android, Linux, macOS и iOS. Для подключения нужна своя подписка.
</p>

<p align="center">
  <a href="https://svoi.space/#download"><b>Скачать SVOI</b></a>
  &nbsp; · &nbsp;
  <a href="https://svoi.space/changelog/">Что нового</a>
  &nbsp; · &nbsp;
  <a href="https://github.com/1atex/svoi/issues">Сообщить об ошибке</a>
  &nbsp; · &nbsp;
  <a href="https://t.me/SVOI_client">Telegram</a>
</p>

**Одна подписка, три ядра в Windows.** При обновлении SVOI сохраняет доступные варианты для Xray, sing-box и Mihomo. Выберите ядро в «Параметрах подключения». Вставлять ссылку заново не нужно. Набор серверов зависит от ответа провайдера.

**Семейный доступ.** Откройте «Профили и перенос» → «Поделиться профилем». На другом компьютере выберите «Получить профиль». Код содержит ссылки подписок и настройки. Передавайте его только доверенным людям, если тариф разрешает совместное использование. Устройства получают отдельные копии профиля.

## Скачать

Все сборки ниже предварительные. Полная история доступна [на сайте](https://svoi.space/changelog/).

| Платформа | Версия | Загрузка |
| :--- | :--- | :--- |
| Windows 10/11 · x64 | [0.7.1 RC5](https://github.com/1atex/svoi/releases/tag/v0.7.1-rc.5) | [Установщик](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.5/SVOI-0.7.1-rc.5-windows-x64-setup.exe) · [Portable ZIP](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.5/SVOI-0.7.1-rc.5-windows-x64.zip) |
| Android 8+ | [Preview 15](https://github.com/1atex/svoi/releases/tag/android-v0.1.0-preview.15) | [APK для телефонов ARM64](https://github.com/1atex/svoi/releases/download/android-v0.1.0-preview.15/SVOI-Android-0.1.0-preview.15-arm64.apk) · [APK x86_64](https://github.com/1atex/svoi/releases/download/android-v0.1.0-preview.15/SVOI-Android-0.1.0-preview.15-x64.apk) |
| Linux · x64 | [0.7.1 RC5](https://github.com/1atex/svoi/releases/tag/linux-v0.7.1-rc.5) | [DEB](https://github.com/1atex/svoi/releases/download/linux-v0.7.1-rc.5/SVOI-0.7.1-rc.5-linux-amd64.deb) · [Архив tar.gz](https://github.com/1atex/svoi/releases/download/linux-v0.7.1-rc.5/SVOI-0.7.1-rc.5-linux-x64.tar.gz) |
| macOS · Apple Silicon | [0.7.1 RC3](https://github.com/1atex/svoi/releases/tag/macos-v0.7.1-rc.3) | [DMG](https://github.com/1atex/svoi/releases/download/macos-v0.7.1-rc.3/SVOI-0.7.1-rc.3-macos-arm64.dmg) |
| iOS 16+ · arm64 | [Preview 10](https://github.com/1atex/svoi/releases/tag/ios-v0.1.0-preview.10) | [IPA для самостоятельной подписи](https://github.com/1atex/svoi/releases/download/ios-v0.1.0-preview.10/SVOI-0.1.0-preview.10-ios-arm64-unsigned.ipa) · [Исходники для Mac](https://github.com/1atex/svoi/releases/download/ios-v0.1.0-preview.10/SVOI-0.1.0-preview.10-ios-source.zip) |

**Android.** При первом подключении разрешите VPN и уведомления. Добавьте виджет «SVOI VPN» на рабочий стол или плитку в быстрые настройки. Нажатие на название сервера в виджете открывает список. В уведомлении видны активный сервер, таймер, кнопки «Сменить сервер» и «Отключить». [Инструкция для Android](https://github.com/1atex/svoi/blob/android-preview/docs/ANDROID.md)

**iPhone.** Подпишите приложение и расширение PacketTunnel совместимыми профилями с правом Network Extension. При обновлении сохраните идентификаторы приложения и расширения. После первого запуска удерживайте значок SVOI, чтобы включить VPN, отключиться или выбрать сервер. Эти действия также доступны через системный виджет «Команды». [Сборка, подпись и проверка туннеля](https://github.com/1atex/svoi/blob/ios-v0.1.0-preview.10/docs/IOS.md)

**Linux.** Установите DEB на Ubuntu 22.04+ или распакуйте архив целиком. Доступны TUN, локальный прокси и Dev Mode. Системный DNS остаётся под управлением Linux. [Установка и права для TUN](docs/LINUX.md)

**macOS.** Доступны системный и локальный прокси. В RC3 нет TUN и нотарификации Apple.

**WARP** доступен на Windows, macOS и Linux. Полные пакеты содержат установщик официального клиента Cloudflare. Установка и первый запуск требуют подтверждения.

## SVOI на телефоне

| iOS · Preview 10 | Android · Preview 15 |
| :---: | :---: |
| <img src="docs/assets/ios10-connection.png" alt="iPhone с активным VPN, списком подписок и пингом серверов" width="270"> | <img src="docs/assets/android15-home.png" alt="Android с активным VPN и управлением подпиской" width="270"> |
| [Инструменты на iPhone](docs/assets/ios10-tools.png) | [Выбор сервера на Android](docs/assets/android15-servers.png) |

<sub>На снимках показаны демонстрационные подписки. [Открыть все скриншоты](https://svoi.space/#phones-title)</sub>

## Подключение в Windows

Выберите сервер слева и подключитесь справа. В небольшом окне управление закреплено снизу. При активном VPN нажатие на другой доступный сервер сразу переключает подключение. Подписки можно перетаскивать, а задержку проверять для одного сервера или всей подписки.

<img src="docs/assets/connection-rc5.png" alt="Главный экран SVOI: кнопка подключения, режим TUN и подписки" width="100%">

<sub>Windows RC5 в классической теме. Подписка и серверы демонстрационные.</sub>

В **Dev Mode** можно проверить узлы подписки через Xray, посмотреть историю IP и экспортировать конфигурации без маршрутизации в JSON или ссылки. Экспорт может содержать ключи доступа. Храните его как саму подписку.

## Возможности Windows

| Подключения | Управление |
| :--- | :--- |
| **Несколько подписок** — импорт по ссылке, из текста или файла. Обновление при запуске. | **Серверы под рукой** — страны, поиск, избранное, сортировка по задержке. |
| **Три режима** — TUN, системный прокси и локальный прокси для ручной настройки. | **Проверка связи** — параллельные проверки через профиль, настраиваемые URL и тайм-аут. Время подготовки ядра учитывается отдельно. |
| **Ядра** — Xray, sing-box и Mihomo. При обновлении SVOI запрашивает варианты подписки для разных ядер. | **Просмотр JSON** — исходная конфигурация и конфигурация, подготовленная для подключения. |
| **Трафик выбранных приложений** — включения и исключения для TUN. | **Перенос профиля** — кодом или файлом, с предпросмотром перед импортом. |
| **zapret 2.0** — обновления Flowseal и автоматический выбор стратегии после полной проверки. | **Обновления SVOI** — проверка, скачивание, SHA-256 и запуск установки из приложения. |

**Оформление.** Material 3 Expressive и восемь тем — классика, светлая, системная, океан, изумруд, роза, AMOLED и Хэллоуин с кнопкой-тыквой. Выбор сохраняется на устройстве; смена темы не отключает VPN.

**Протоколы.** VLESS · VMess · Trojan · Shadowsocks · Hysteria2 (Windows с beta.11, Android с Preview 7). Также поддерживается импорт полных профилей Xray; доступность конкретного транспорта зависит от конфигурации и версии ядра.

Hysteria2: ссылки `hy2://` и `hysteria2://`, TLS, Salamander и переключение портов. Текущий Xray не поддерживает `insecure=1`; ссылки с `pinSHA256`, Gecko, Realm и неподдерживаемыми расширениями отклоняются при импорте с объяснением. Полные Xray JSON-профили позволяют задавать дополнительные параметры ядра.

В Windows внутри раздела **zapret → Telegram-прокси** доступен [tg-ws-proxy от Flowseal](https://github.com/Flowseal/tg-ws-proxy): запуск и остановка, подключение Telegram Desktop, локальная ссылка и журнал. Компонент входит в сборку и обновляется вместе с SVOI.

## Первый запуск в Windows

1. **Установите SVOI.** [Установщик Windows x64](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.5/SVOI-0.7.1-rc.5-windows-x64-setup.exe) уже содержит Xray, Wintun и необходимые библиотеки. WebView2 не нужен.
2. **Добавьте свою подписку.** Вставьте ссылку или импортируйте конфигурацию из файла / текста.
3. **Выберите сервер и подключитесь.** На новой установке выбран TUN («Все приложения»). Для него нужны права администратора. Сохранённый выбор режима при обновлении не меняется.

**Экономия памяти на Windows.** Стрелка вниз в заголовке сворачивает SVOI в трей. Через несколько секунд приложение очищает кэш интерфейса. В разделе **Настройки → Автоматизация** можно включить **Экономичный режим в трее**. Тогда через 30 секунд SVOI выгрузит интерфейс, сохранив работу VPN. Открытые диалоги и незавершённые операции могут отложить выгрузку. Возврат из трея займёт немного дольше. Пункт «Отключить и выйти» завершает соединение.

Предпочитаете без установки? [Скачайте portable ZIP](https://github.com/1atex/svoi/releases/download/v0.7.1-rc.5/SVOI-0.7.1-rc.5-windows-x64.zip), распакуйте **весь архив** и запустите `svoi.exe`.

Установщик предлагает запуск после установки. Ярлык на рабочем столе и запуск от имени администратора включены по умолчанию; флажки можно снять. При запуске с повышенными правами Windows покажет запрос UAC.

## Автозапуск Windows

В разделе **Настройки → Автоматизация** включите запуск SVOI при входе в Windows и, при необходимости, последней выбранной стратегии zapret. Приложение запустится в трее; VPN подключается вручную. Настройка требует прав администратора и создаёт задачу только для текущего пользователя. Для zapret предварительно выберите стратегию на его странице.

## Обновления

- **Windows RC5** проверяет версии через GitHub. Автоматическую загрузку можно включить в настройках. Перед установкой SVOI проверяет подпись и SHA-256, затем останавливает соединение и показывает ход установки. После перезапуска подключитесь заново.
- **Android Preview 15** проверяет версию через [svoi.space](https://svoi.space/updates.json). Если сайт недоступен, приложение обращается к GitHub. APK загружается из GitHub Releases. Перед установкой проверяются размер, контрольная сумма и подпись. Preview 15 можно установить поверх Preview 14.
- **Linux, iOS и macOS** обновляются вручную. В Linux RC5 проверка версии доступна в настройках. В iOS Preview 10 откройте «Настройки → О приложении → Проверить обновления».

<details>
<summary><b>Перенос с прежнего WebView-клиента</b></summary>

В beta.4 рабочие данные находятся в `%APPDATA%/SVOI`. Данные beta.3 и более ранних версий из `SVOI-Flutter` переносятся автоматически; исходная папка сохраняется. Если в `SVOI` уже были данные прежнего WebView-клиента, они сохраняются отдельно в `SVOI-backup-…`. Папки данных и коды переноса содержат доступ к подпискам — не публикуйте их.

</details>

## Интернетометр

«Инструменты → Скорость» сравнивает прямое подключение и до трёх выбранных серверов. Загрузка, отдача и HTTPS-отклик измеряются до svoi.space; графики показывают фактические изменения скорости с общей шкалой. Короткие выборки отмечаются и не используются для процентного сравнения.

Перед тестом отключите TUN. До 48 МиБ полезных данных на маршрут плюс сетевые накладные расходы; проверку можно остановить. Уход с экрана и сворачивание останавливают тест. Это скорость до одного узла, а не гарантированная скорость всех сайтов. [Методика и тестовый узел](deploy/speed/README.md).

## Ограничения и обратная связь

- Проверка одного HTTPS-адреса не гарантирует доступность всех сайтов. Отметка `n/a` не блокирует подключение.
- Совместимость TUN и zapret зависит от стратегии и сети. Kill switch пока отсутствует.
- Перенос профиля не отменяет серверные ограничения провайдера.

Нашли проблему? [Создайте issue](https://github.com/1atex/svoi/issues), укажите версию, режим подключения и шаги воспроизведения. Удалите из журналов ключи, ссылки на подписки и коды переноса.

---

<details>
<summary><b>Разработчикам: сборка, архитектура и выпуск релизов</b></summary>

## Разработка

[Архитектура и выпуск](docs/ARCHITECTURE.md) · [Как предложить изменение](CONTRIBUTING.md) · [Сообщить об уязвимости](SECURITY.md)

- [Flutter: сборка, тесты и архитектура](flutter_client/README.md)
- [Примечания к релизу](flutter_client/RELEASE-NOTES.md)
- [Структура исходников](docs/DEVELOPMENT.md)
- [Измерения производительности](docs/PERFORMANCE.md)

Для сборки Windows нужны Go, Flutter 3.47.7, Visual Studio с C++ Desktop workload и Inno Setup 6:

```powershell
./scripts/prepare-core.ps1
./flutter_client/build-prototype.ps1 -FlutterSdk C:/path/to/flutter
```

Скрипт проверяет исходники и собирает приложение, ZIP, установщик и SHA-256 в `releases/v<версия>/`. SDK, пользовательские данные и сборки исключены из Git.

## Выпуск обновления

1. Обновите `nativeVersion` в `backend/main.go`, версию в `flutter_client/pubspec.yaml`, `clientVersion` в `flutter_client/lib/features.dart`, версию сборочного скрипта и release notes.
2. Выполните проверки и соберите пакет локально.
3. Отправьте коммит и тег `v<версия>` в GitHub.

Workflow `.github/workflows/release.yml` проверит версии, скачает закреплённые SDK и Xray с проверкой SHA-256, выполнит тесты и опубликует установщик, ZIP и контрольные суммы. Версии с суффиксом, включая beta и rc, публикуются как предварительные. Только стабильная версия Windows получает отметку Latest. Дождитесь успешного workflow перед объявлением релиза. Исходники Windows в `main` и Android в `android-preview` используют метаданные svoi.space с резервной проверкой в GitHub. Файлы остаются в GitHub Releases. Обновление метаданных сайта выполняется раз в 15 минут.

Иконки экспортируются из исходной аватарки: `python assets/brand/export-icons.py` (Pillow).

</details>

## Лицензия

SVOI распространяется под [MIT](LICENSE). Лицензии Xray, Wintun, Flutter и зависимостей включены в дистрибутив.

<p align="center"><b>На связи со своими.</b></p>
