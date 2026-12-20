# VerifSDK для iOS

SDK проводит пользователя через проверку документов, заполнение данных, селфи
и проверку фото профиля. Для FACE_AUTH на iOS 14 предусмотрена оценка наклона по
landmarks Vision с обычной фронтальной камеры. Её точность не подтверждена для
всех устройств. Сборка с deployment target iOS 14.0 не подтверждает запуск на
этой версии iOS. Остальные liveness-процессы требуют iOS 15.0 или новее.
Вы подключаете пакет, получаете сессию от своего сервера и открываете экран SDK.
Набор шагов определяется процессом проверки, настроенным на сервере.

Поставка **SDK 0.5.0** содержит один `VerifSDK.xcframework` и отдельный ресурсный
bundle. При подключении через SwiftPM ресурсы доставляются автоматически.
Если вы обновляетесь с 0.1.x, прочитайте раздел «Обновление с 0.1.x» ниже.

## Что понадобится

- Приложение на **iOS 14.0** или новее, на SwiftUI или UIKit.
- Ваш сервер, который может получить сессию проверки в Verif.
- Интернет и разрешение камеры. Для настоящей съёмки нужен физический iPhone.

Для подключения готового пакета **не нужны Tuist, Docker и сборка SDK из исходников**.

## 1. Подключите пакет

1. В Xcode откройте **File → Add Package Dependencies…**.
2. Вставьте адрес `https://github.com/verif-online/msdk-ios`.
3. Выберите версию **Exact Version → 0.5.0**.
4. Добавьте продукт **VerifSDK** в target приложения.
5. В файле запуска проверки добавьте `import VerifSDK`.

SwiftPM сам подключит фреймворки и ресурсы. Отдельно импортировать дизайн-систему
или копировать `VerifSDKResources.bundle` при таком подключении не нужно.
Для переданного вам локального пакета выберите **Add Local…** и каталог с его
`Package.swift`, затем тот же продукт `VerifSDK`.

## 2. Разрешите доступ к камере

В **Info.plist приложения** добавьте `Privacy - Camera Usage Description`
(`NSCameraUsageDescription`). Например, XML-запись выглядит так.

```xml
<key>NSCameraUsageDescription</key>
<string>Камера нужна, чтобы сфотографировать документ и сделать селфи для проверки личности.</string>
```

Сам запрос разрешения покажет SDK. Без этого ключа iOS не позволит нормально
открыть камеру. Если пользователь запретил доступ, изменить решение он сможет
в настройках приложения на iPhone. Перевод системного запроса задаёт ваше
приложение, а не настройки строк SDK.

## 3. Получите сессию от своего сервера

1. Приложение просит **ваш сервер** начать проверку пользователя.
2. Ваш сервер вызывает `POST /sdk/init` в Verif и обрабатывает ошибки этого запроса.
3. Ваш сервер возвращает приложению `token` и `expiresAt`.
4. Приложение передаёт эти значения в SDK.

API-ключи, секреты и расчёт подписи остаются на сервере. В приложение их добавлять
не нужно. В этом способе запуска SDK сам не вызывает `/sdk/init`.

Преобразуйте `expiresAt` из ответа своего сервера в Swift `Date`. Это момент
окончания действия токена, **не количество секунд**. Формат даты определяет ваш сервер.

```swift
import Foundation
import VerifSDK

func makeConfiguration(
    token: String,
    expiresAt: Date,
    baseURL: URL
) throws -> VerifSessionConfiguration {
    let session = try SdkSessionCredentials(token: token, expiresAt: expiresAt)
    return try VerifSessionConfiguration(
        session: session,
        baseURL: baseURL,
        locale: Locale(identifier: "ru")
    )
}
```

Передайте в эту функцию токен и дату из ответа вашего сервера, не тестовые
константы. Токен допустим без префикса или с одним `Bearer `.
Не сохраняйте его в логах и репозитории.

Возьмите `baseURL` из настроек интеграции для вашего окружения. Это HTTPS-адрес
SDK API, который ваш сервер использовал для `POST /sdk/init` при создании данной
сессии. Домен может различаться у клиентов и между окружениями.

Передайте схему, домен и порт, если он задан. Опустите путь `/sdk/init` и префикс
`/sdk`, учётные данные, параметры и фрагмент. Допустим завершающий `/`.
При неверном адресе инициализатор выбрасывает `VerifError` с кодом
`invalid-base-url`. Обработайте его до запуска SDK.

Активная проверка живости требует SDK API 2.0.0 и серверного процесса с
`proofType: LIVENESS`. Дополнительный вызов из приложения не нужен: SDK сам
откроет фронтальную камеру, покажет движения и отправит фото и короткое видео.
Звук не записывается, разрешение микрофона не требуется. После каждого движения
нужно вернуть голову в исходное положение. При ошибке SDK предложит повторить
попытку. Обычное селфи и селфи с документом снимаются по кнопке камеры.
После снимка SDK автоматически отправляет фото.

## 4. Откройте проверку

Выберите пример для вашего интерфейса. `configuration` — конфигурация из предыдущего
шага. Перед новой попыткой получите новую сессию и подготовьте новую конфигурацию.
Токен проверки не является постоянным ключом приложения.

### SwiftUI

Передайте готовую конфигурацию в `session`. Модификатор откроет проверку на весь
экран и вызовет обработчик один раз после закрытия. Для отмены присвойте `nil`.

```swift
import SwiftUI
import VerifSDK

@MainActor
struct VerificationButton: View {
    let configuration: VerifSessionConfiguration
    let onResult: @MainActor (VerifResult) -> Void

    @State private var session: VerifSessionConfiguration?

    var body: some View {
        Button("Начать проверку") { session = configuration }
            .disabled(session != nil)
            .verifFlow(session: $session, onFlowFinished: onResult)
    }
}
```

Этот пример показывает одну попытку с уже полученной конфигурацией. Для
следующей проверки получите свежую сессию. Обработайте техническую ошибку
SDK через `.error(Error)` в `VerifResult`.

Подключайте модификатор к стабильному экрану без конкурирующей модальной
презентации. Если нужно убрать экран, сначала присвойте `nil` и дождитесь
результата. Если приложение передало новую сессию во время проверки, текущая
продолжится. Новая откроется после завершения текущей, если она осталась в
`session` после обработчика результата.

#### Получение сессии через ObservableObject

ViewModel получает конфигурацию от бэкенда приложения и хранит состояние
загрузки. Экран владеет моделью через `@StateObject` и передаёт SDK binding.
Замыкание `createSession` подключает ваш сервис. Ошибка этого запроса
остаётся в приложении. Результат проверки приходит через `onResult`.

```swift
@MainActor
final class VerificationViewModel: ObservableObject {
    @Published var session: VerifSessionConfiguration?
    @Published private(set) var isPreparing = false
    @Published private(set) var preparationFailed = false

    private let createSession: @MainActor () async throws -> VerifSessionConfiguration
    private var preparation: Task<Void, Never>?

    init(createSession: @escaping @MainActor () async throws -> VerifSessionConfiguration) {
        self.createSession = createSession
    }

    func start() {
        guard preparation == nil, session == nil else { return }
        isPreparing = true
        preparationFailed = false

        preparation = Task { [weak self, createSession] in
            do {
                let configuration = try await createSession()
                guard !Task.isCancelled, let self else { return }
                self.finishPreparation()
                self.session = configuration
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.finishPreparation()
                self.preparationFailed = true
            }
        }
    }

    func cancelPreparation() {
        preparation?.cancel()
        finishPreparation()
    }

    private func finishPreparation() {
        preparation = nil
        isPreparing = false
    }
}

@MainActor
struct VerificationScreen: View {
    @StateObject private var model: VerificationViewModel
    let onResult: @MainActor (VerifResult) -> Void

    init(
        createSession: @escaping @MainActor () async throws -> VerifSessionConfiguration,
        onResult: @escaping @MainActor (VerifResult) -> Void
    ) {
        _model = StateObject(wrappedValue: VerificationViewModel(createSession: createSession))
        self.onResult = onResult
    }

    var body: some View {
        VStack {
            Button("Начать проверку", action: model.start)
                .disabled(model.isPreparing || model.session != nil)

            if model.isPreparing {
                ProgressView()
            }

            if model.preparationFailed {
                Text("Не удалось получить сессию. Попробуйте ещё раз.")
            }
        }
        .onDisappear(perform: model.cancelPreparation)
        .verifFlow(session: $model.session, onFlowFinished: onResult)
    }
}
```

Для собственной навигации доступен `Verif.start(configuration:presentation:...)`.
С контроллером вызывайте `didDismiss()` после фактического закрытия. Без
контроллера конечный callback служит сигналом приложению закрыть экран.

### UIKit

Передайте **уже показанный** `UINavigationController`, поверх которого сейчас
не открыт другой экран. SDK покажет проверку модально. Пример закрывает именно
экран SDK, а не навигацию вашего приложения.

```swift
import UIKit
import VerifSDK

@MainActor
func showVerification(
    from navigationController: UINavigationController,
    configuration: VerifSessionConfiguration,
    onResult: @escaping (VerifResult) -> Void,
    onFailure: @escaping (Error) -> Void
) {
    guard navigationController.viewIfLoaded?.window != nil,
          navigationController.presentedViewController == nil else {
        return
    }

    Verif.start(
        configuration: configuration,
        navigationController: navigationController,
        onFlowFinished: onResult,
        onError: onFailure
    )
}
```

Вызывайте эту функцию после появления экрана приложения, например из кнопки.
Не передавайте невидимый navigation controller. Для него SDK заменит содержимое
стека, а не покажет модальный экран.

## 5. Обработайте результат и ошибку

Подключите **оба** обработчика.

| Обработчик | Когда вызывается |
| --- | --- |
| `onFlowFinished` | Пользователь завершил экран проверки или отменил её. Аргумент — `VerifResult`. |
| `onError` | Пользователь вышел с экрана технической ошибки. Аргумент — `Error`, который можно привести к `VerifError`. |

Результат можно разобрать в `onFlowFinished`.

```swift
func message(for result: VerifResult) -> String {
    switch result {
    case .approved:
        return "Проверка пройдена"
    case .rejected(_):
        return "Проверка не пройдена"
    case .review:
        return "Данные отправлены, решение ещё не получено"
    case .unavailable:
        return "Проверка больше недоступна"
    case .cancelled:
        return "Пользователь закрыл проверку"
    case .error(_):
        return "Не удалось завершить проверку"
    @unknown default:
        return "Неизвестный результат проверки"
    }
}
```

SDK не отправляет одну и ту же ошибку в оба обработчика. Если задан `onError`,
она приходит только туда. Без него результат передаётся в `onFlowFinished` как `.error`.
Для обработки причины используйте `VerifError.code` и, если он есть,
`VerifError.correlationId`. Не разбирайте `localizedDescription` как код ошибки.

Модификатор `.verifFlow(session:)` и UIKit закрывают экран SDK до конечного
callback. Из этого обработчика можно открыть следующий экран. В ручной SwiftUI
интеграции без контроллера callback служит сигналом приложению закрыть SDK.

Загрузка фото ещё не означает успешную проверку. Пока сервер обрабатывает данные,
SDK показывает ожидание. Если пользователь выходит после подтверждённой отправки,
возвращается `.review`, а до отправки — `.cancelled`. Новый запрос данных от сервера
снова требует действий пользователя и не считается завершённой отправкой.
`.approved` означает одобрение, а не просто отправку файлов. Техническую
недоступность проверки не трактуйте как отказ пользователю.

## Если сессия успела истечь

Необязательный обработчик `refreshSession` позволяет получить новую сессию через
ваш сервер. Обработчик можно передать при создании конфигурации.

```swift
func configurationWithRenewal(
    session: SdkSessionCredentials,
    baseURL: URL,
    fetchReplacement: @escaping @Sendable () async throws -> SdkSessionCredentials
) throws -> VerifSessionConfiguration {
    try VerifSessionConfiguration(
        session: session,
        baseURL: baseURL,
        refreshSession: fetchReplacement
    )
}
```

`fetchReplacement` — функция **вашего приложения**, не готовый метод SDK. Она должна
вернуть сессию **той же проверки, того же пользователя и того же окружения**.
При неудаче выбросите ошибку. Не делайте бесконечный цикл запросов. Обработчик
должен поддерживать отмену запроса при закрытии SDK.

Без него истечение токена или отказ авторизации завершат попытку ошибкой.
После обновления SDK повторяет отклонённый API-запрос не более одного раза.
На получение новой сессии даётся 45 секунд. При ошибке или тайм-ауте SDK показывает
экран связи с кнопкой «Повторить». Повтор запускается только пользователем. За
проверку допускаются максимум 3 последовательных неуспеха и 10 обращений. Успешное
обновление сбрасывает последовательные неуспехи, но не общий счётчик.
Обновление не гарантирует продолжение уже начатой загрузки. Если сервер больше
не принимает её, может понадобиться повторить шаг.

## Локальные строки SDK

`locale: Locale(identifier: "ru")` выбирает русский язык, `"en"` — английский.
Без явного `locale` SDK учитывает предпочтения устройства. Пресет может
ограничить языки и включить переключатель. При сбое переключения сохраняются
подтверждённый язык, текущий шаг и введённые данные. Для замены отдельных
надписей используйте именованные поля `VerifLocalizationOverrides`.

```swift
func configurationWithCustomText(
    session: SdkSessionCredentials,
    baseURL: URL
) throws -> VerifSessionConfiguration {
    try VerifSessionConfiguration(
        session: session,
        baseURL: baseURL,
        locale: Locale(identifier: "ru"),
        localizationOverrides: .init(
            common: .init(next: "Продолжить"),
            consent: .init(navigationTitle: "Проверка личности"),
            avatar: .init(
                cameraPermissionHint: "Разрешите доступ к камере в настройках приложения",
                cameraRetry: "Проверить доступ"
            )
        )
    )
}
```

Передавайте только нужные замены. Остальные надписи останутся стандартными.
`nil`, пустая строка и строка из одних пробелов не заменяют встроенный текст.
SDK не переводит именованные строки. Язык этих замен выбираете вы.

Для текстов на обоих языках передайте карты в любой из двух конфигураций.

```swift
let overrides = VerifLocalizationOverrides(msdkTextsByLanguage: [
    "ru": ["msdk_overview_headline": "Проверка личности"],
    "en": ["msdk_overview_headline": "Identity verification"]
])

let configuration = try VerifSessionConfiguration(
    session: session,
    baseURL: baseURL,
    localizationOverrides: overrides
)
```

SDK выбирает карту фактического языка при старте и после переключения.
Приоритет имеют именованные поля, затем карта приложения, пресет и встроенный
перевод. Плоская карта `msdkTexts` применяется для любого языка.
Для `msdk_gallery_file_rules` нужны параметры `{formats}` и `{max}`.

Настройки не меняют тексты с сервера и системный запрос камеры. Изменения применяются
при следующем запуске SDK, не к уже открытому экрану. Открывайте **только одну
проверку одновременно**. Языковые настройки сейчас общие.

## Цвета SDK

Меняйте нужные поля структуры `VerifTheme.Palette` и передавайте тему в конфигурацию.

```swift
import SwiftUI
import VerifSDK

func configurationWithCustomColors(
    session: SdkSessionCredentials,
    baseURL: URL
) throws -> VerifSessionConfiguration {
    var theme = VerifTheme.default
    theme.palette.primaryButtonBackground = Color("VerificationButton", bundle: .main)
    theme.palette.primaryButtonForeground = Color("VerificationOnButton", bundle: .main)
    theme.palette.link = Color("VerificationLink", bundle: .main)

    return try VerifSessionConfiguration(
        session: session,
        baseURL: baseURL,
        theme: theme
    )
}
```

Сначала создайте эти три Color Set в `Assets.xcassets` приложения. Для каждого
задайте варианты **Any/Dark**. SDK использует адаптивный `Color`, отдельные
`lightColors`/`darkColors` не нужны. Для ресурсов другого модуля укажите его bundle.

| Что настроить | Поле `theme.palette` |
| --- | --- |
| Фон экранов и карточек | `background`, `surface` |
| Основной и второстепенный текст | `primaryText`, `secondaryText` |
| Фон и текст включённой основной кнопки | `primaryButtonBackground`, `primaryButtonForeground` |
| Ссылка согласия | `link` |
| Значок документа и фон под ним | `documentStep`, `documentStepBackground` |
| Значок селфи и фон под ним | `selfieStep`, `selfieStepBackground` |
| Успешный результат и ошибка | `success`, `error` |

Остальные цвета можно не задавать. Без замены новых ролей сохраняется прежний вид.
Кнопка следует `primaryText` / `background`, ссылка — `documentStep`, селфи — `success`.
Фон значка — его акцент с прозрачностью 0.12. Неактивная кнопка использует
`surfaceMuted` и приглушённый `primaryText`. `accentStart` / `accentEnd` не управляют кнопкой.

## Общие настройки с Android и React Native

Существующий `VerifTheme.Palette` остаётся структурой. Если у приложения уже есть
общая тема v7. Её значения можно передать через адаптер.

```swift
var sharedTheme = VerifThemeV7()
sharedTheme.colors.light.primary = "#2563EB"
sharedTheme.colors.dark.primary = "#60A5FA"
sharedTheme.typography.bodySizeSp = 16
sharedTheme.shapes.inputCornerRadiusDp = 8

let theme = VerifTheme(v7: sharedTheme)
```

Передайте `theme` в конфигурацию SDK. Цвета задаются как `#RRGGBB` или
`#RRGGBBAA`, где последние две цифры — прозрачность. На iOS размеры текста
и скругления считаются в points. Неверное поле заменяется встроенным значением,
остальные настройки продолжают действовать. Светлая и тёмная схемы выбираются
по настройке устройства.

Общий каталог текстов можно передать плоской картой или картами RU и EN.
Пример выбора карты фактического языка приведён в разделе «Локальные строки SDK».
Серверные названия, причины и системный запрос камеры не заменяются.

## Обновление приложения

В 0.2.0 дизайн-система включена в основной фреймворк. В коде приложения оставьте
только `import VerifSDK`. Прямые `import VerifSDKDesignSystem` удалите, а имена вида
`VerifSDKDesignSystem.VerifTheme` замените на `VerifTheme` после импорта SDK.

При ручной интеграции удалите старый `VerifSDKDesignSystem.xcframework` из зависимостей
приложения. Новая поставка содержит только `VerifSDK.xcframework` и
`VerifSDKResources.bundle`. Не подключайте старую и встроенную дизайн-систему одновременно.
Пересоберите приложение и бинарные обёртки с новой версией SDK.

Добавьте в обработку результатов `.review` и `.unavailable`, ошибки разбирайте
через `VerifError`, а не по тексту сообщения. Если вы раньше вручную закрывали
SDK из callback UIKit navigation entrypoint, удалите повторный `dismiss`.
Для собственного `UIHostingController` или React Native используйте managed
presentation и подтверждайте фактическое закрытие из UIKit `dismiss` completion.

Для проверки фото профиля сервер приложения получает сессию через `/sdk/init`
с `additionalCheckId` вместо `flowId`. Приложение передаёт токен и срок действия
через прежний `VerifSessionConfiguration`. Для продления сервер выдаёт новую
сессию той же дополнительной проверки.

### Переход на 0.5.0

Во всех вызовах `VerifSessionConfiguration` и `VerifConfiguration` передайте
`baseURL` и используйте `try`. Это относится и к нативным обёрткам. Передайте
HTTPS-адрес SDK API из настроек вашей интеграции в выбранном окружении. Для
`baseURL` возьмите схему, домен и порт из адреса запроса `POST /sdk/init`. Порт
при наличии должен быть от 1 до 65535. Обработайте `invalid-base-url` до запуска
SDK. Формат серверной сессии сохраняется.

Для существующего подписанного входа адрес передаётся так же.

```swift
func signedConfiguration(
    credentials: SdkInitCredentials,
    baseURL: URL
) throws -> VerifConfiguration {
    try VerifConfiguration(sdkInit: credentials, baseURL: baseURL)
}
```

Без параметра `theme` SDK использует тему пресета, если она доступна.
Явная тема, включая `theme: .default`, применяется целиком. Логотип,
название компании, языки и тексты пресета действуют независимо от темы.
Шапка показывает логотип или название компании, а при их отсутствии на
подходящих экранах может показывать прогресс по требованиям.

## Регистрация и выбор файла

Если требования сервера включают `REGISTRATION_PAGE` и
`TEMPORARY_REGISTRATION`, SDK показывает постоянную, временную регистрацию или
один общий шаг. Общий шаг применяется, когда сервер передал оба типа в одном
варианте либо в двух однозначно сопоставимых вариантах одного `allowedOptions`.
У таких вариантов должны совпадать `proofType` и остальные вложения. Для общего
шага SDK отправляет `REGISTRATION_PAGE` при любом порядке вариантов. Основной
разворот документа снимается отдельно.

Источники документа определяет текущее требование сервера. В режиме «Только файл»
SDK показывает экран выбора с допустимыми форматами и пределом размера без
запроса доступа к камере. Рамка и обрезка учитывают тип и сторону документа.
Для обычного селфи и селфи с документом нужна камера. Если JPEG запрещён,
SDK завершает проверку с `FILE_FORMAT_NOT_ALLOWED`. Фото профиля использует
правила своего требования. Для активной проверки живости нужна камера.

Подписи новых действий можно переопределить именованными полями `document` и
`avatar` у `VerifLocalizationOverrides`. Задайте только нужные поля.

```swift
var copy = VerifLocalizationOverrides()
copy.avatar.photos = "Фото"
copy.avatar.files = "Файлы"
copy.document.permanentRegistrationTitle = "Постоянная регистрация"
copy.document.temporaryRegistrationTitle = "Временная регистрация"
copy.document.eitherRegistrationTitle = "Постоянная или временная регистрация"
copy.document.eitherRegistrationOverview = "Разворот с фото и регистрация"

let configuration = try VerifSessionConfiguration(
    session: session,
    baseURL: baseURL,
    localizationOverrides: copy
)
```

Если именованное поле пустое или равно `nil`, SDK ищет перевод в карте
приложения, затем в пресете и встроенных строках. Эти замены не меняют
серверный каталог и системные запросы разрешений. Локализация общая для
процесса, поэтому запускайте по одной проверке за раз.

## Перед выпуском приложения

- Пройдите проверку на реальном iPhone и проверьте камеру, документ, селфи и завершение.
- Проверьте запрет камеры, потерю сети, отмену и истечение сессии.
- Убедитесь, что SDK закрывается один раз и обработчики не запускают его заново автоматически.
- Проверьте обе темы, большой системный шрифт и нужные языки.
- Для production используйте production-адрес и соответствующую сессию.

Если новые настройки не находятся в автодополнении, проверьте версию пакета.
Обновление README не обновляет скачанный бинарный SDK.

Для старых интеграций сохранён подписанный вход `VerifConfiguration.sdkInit`.
В новой интеграции используйте готовую сессию.
