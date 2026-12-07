import SwiftUI
import Security
import AuthenticationServices

struct ParentSettingsView: View {
    @Bindable var preferences: ParentPreferences
    let generatedHeroImageStore: GeneratedHeroImageStore
    var learningViewModel: LearningViewModel? = nil
    let onDone: () -> Void
    @Environment(\.authorizationController) private var authorizationController

    @State private var showingResetJourney = false
    @State private var apiKeyDraft = ""
    @FocusState private var apiKeyFocused: Bool
    @State private var connectionCheckRequest: UUID?
    @State private var showingPrivateKey = false
    @State private var showingDeleteHeroConfirmation = false
    @State private var errorMessage: String?
    @State private var activeSheet: ParentSheet?
    @State private var withdrawingAgreement = false
    @State private var withdrawalMessage: String?
    @State private var signInAfterAgreement = false

    private enum ParentSheet: String, Identifiable {
        case agreement, signInAgreement, accountDeletion
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                if let model = learningViewModel, let journeys = model.journeys {
                    Section(copy(de: "Lernreise", en: "Learning journey", ru: "Путь обучения")) {
                        LabeledContent(copy(de: "Aktives Kind", en: "Selected child", ru: "Выбранный ребёнок"), value: journeys.selected.name)
                        Button(copy(de: "Lernreise zurücksetzen", en: "Reset journey", ru: "Сбросить путь"), role: .destructive) {
                            showingResetJourney = true
                        }
                        .accessibilityIdentifier("reset-journey")
                        .confirmationDialog(copy(de: "Lernreise von \(journeys.selected.name) zurücksetzen?", en: "Reset \(journeys.selected.name)'s journey?", ru: "Сбросить путь для \(journeys.selected.name)?"), isPresented: $showingResetJourney, titleVisibility: .visible) {
                            Button(copy(de: "Diese Lernreise löschen", en: "Erase this journey", ru: "Стереть этот путь"), role: .destructive) { model.resetJourney() }
                        } message: {
                            Text(copy(de: "Sterne, Fortschritt und Antworten dieses Kindes werden gelöscht. Andere Kinder behalten ihre Lernreise.", en: "This child's stars, progress and answers will be erased. Other children's journeys are kept.", ru: "Звёзды, прогресс и ответы этого ребёнка будут удалены. Пути других детей сохранятся."))
                        }
                    }
                }
                // Sign in with Apple, online access and API keys exist only with AI features.
                if AppFeatures.isAIEnabled {
                    ParentAccountSection(preferences: preferences,
                        onSignIn: beginSignIn,
                        onReviewAgreement: { activeSheet = .agreement },
                        onDeleteAccount: { activeSheet = .accountDeletion })
                    onlineAccessSection
                    privateKeySection
                }
                Section(copy(de: "Sprache", en: "Language", ru: "Язык")) {
                    Toggle(copy(de: "Gerätesprache verwenden", en: "Use device language", ru: "Язык устройства"), isOn: $preferences.followsDeviceLanguage)
                        .accessibilityIdentifier("device-language-toggle")
                    if !preferences.followsDeviceLanguage {
                    Picker(copy(de: "Sprache des Kindes", en: "Child's language", ru: "Язык ребёнка"), selection: $preferences.language) {
                        Text("Deutsch").tag(InterfaceLanguage.german)
                        Text("English").tag(InterfaceLanguage.english)
                        Text("Русский").tag(InterfaceLanguage.russian)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("language-picker")
                    }
                }

                Section {
                    Toggle(copy(de: "Wie auf dem Gerät", en: "Use device setting", ru: "Как на устройстве"),
                           isOn: $preferences.followsDeviceClockFormat)
                        .accessibilityIdentifier("device-clock-format-toggle")
                    if !preferences.followsDeviceClockFormat {
                        Toggle(copy(de: "24-Stunden-Format", en: "24-hour format", ru: "24-часовой формат"),
                               isOn: $preferences.uses24HourClock)
                            .accessibilityIdentifier("24-hour-clock-toggle")
                    }
                } header: {
                    Text(copy(de: "Uhr", en: "Clock", ru: "Часы"))
                } footer: {
                    Text(preferences.uses24HourClock
                         ? copy(de: "Aufgaben zeigen Zeiten von 0:00 bis 23:59, zum Beispiel 16:30.",
                                en: "Questions use times from 0:00 to 23:59, for example 16:30.",
                                ru: "В заданиях время от 0:00 до 23:59, например 16:30.")
                         : copy(de: "Aufgaben zeigen Zeiten von 1:00 bis 12:59, zum Beispiel 4:30.",
                                en: "Questions use times from 1:00 to 12:59, for example 4:30.",
                                ru: "В заданиях время от 1:00 до 12:59, например 4:30."))
                }

                // Voice, Hero Lab and account settings exist only with AI features.
                if AppFeatures.isAIEnabled {
                    Section {
                        LabeledContent(copy(de: "Mit deinem Zeithelden sprechen", en: "Talk to your Time Hero", ru: "Поговорить с Героем времени"),
                            value: preferences.hasCloudVoiceConsent ? copy(de: "Erlaubt", en: "Allowed", ru: "Разрешено") : copy(de: "Aus", en: "Off", ru: "Выкл."))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(copy(de: "Mit deinem Zeithelden sprechen", en: "Talk to your Time Hero", ru: "Поговорить с Героем времени"))
                        .accessibilityValue(preferences.hasCloudVoiceConsent ? copy(de: "Erlaubt", en: "Allowed", ru: "Разрешено") : copy(de: "Aus", en: "Off", ru: "Выкл."))
                        .accessibilityIdentifier("voice-online-toggle")
                        LabeledContent(copy(de: "Helden gestalten", en: "Create heroes", ru: "Создавать героев"),
                            value: preferences.hasHeroGenerationConsent ? copy(de: "Erlaubt", en: "Allowed", ru: "Разрешено") : copy(de: "Aus", en: "Off", ru: "Выкл."))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(copy(de: "Helden gestalten", en: "Create heroes", ru: "Создавать героев"))
                        .accessibilityValue(preferences.hasHeroGenerationConsent ? copy(de: "Erlaubt", en: "Allowed", ru: "Разрешено") : copy(de: "Aus", en: "Off", ru: "Выкл."))
                        .accessibilityIdentifier("hero-online-toggle")
                        Button(copy(de: "Datenschutz und Berechtigungen", en: "Privacy and permissions", ru: "Конфиденциальность и разрешения")) { activeSheet = .agreement }
                            .accessibilityIdentifier("privacy-permissions-button")
                        if let receipt = preferences.agreementAcceptance {
                            Text(copy(de: "Bestätigte Version: ", en: "Confirmed version: ", ru: "Подтверждённая версия: ") + receipt.document.version)
                                .font(.footnote)
                            Text(receipt.serverAcceptedAt.map { Date(timeIntervalSince1970: $0 / 1000) } ?? receipt.acceptedAt,
                                 format: .dateTime.day().month().year().hour().minute()).font(.footnote)
                        }
                        if preferences.hasCurrentAgreement || ParentAccount.shared.signedIn {
                            Button(copy(de: "Online-Berechtigungen widerrufen", en: "Withdraw online permissions", ru: "Отозвать онлайн-разрешения"), role: .destructive) {
                                withdrawAgreement()
                            }
                            .disabled(withdrawingAgreement)
                            .accessibilityIdentifier("withdraw-agreement")
                        }
                        if withdrawingAgreement { ProgressView() }
                        if let withdrawalMessage { Text(withdrawalMessage).font(.footnote).accessibilityIdentifier("withdrawal-status") }
                        if preferences.hasAnyOnlineFeatureEnabled {
                            let status = onlineSetupStatus
                            Label(
                                status.message,
                                systemImage: status.symbol
                            )
                            .foregroundStyle(status.color)
                        }
                    } header: {
                        Text(copy(de: "Online-Berechtigungen", en: "Online permissions", ru: "Онлайн-разрешения"))
                    } footer: {
                        Text(copy(
                            de: "Online derzeit nur für Erwachsene mit erfundenen Testinhalten. Audio und Ideen werden von OpenAI verarbeitet. Offline-Uhrentraining bleibt ohne Einwilligung nutzbar.",
                            en: "Online features currently allow adults using fictional test content only. OpenAI processes audio and ideas. Offline clock practice remains available without consent.", ru: "Сейчас онлайн-функции доступны только взрослым с вымышленным тестовым контентом. OpenAI обрабатывает звук и идеи. Офлайн-тренировка с часами доступна без согласия."
                        ))
                    }

                    Section {
                        Label("GPT-Live 1", systemImage: "waveform")
                        Text(copy(de: "Einmal starten und auf Deutsch oder Englisch sprechen. Dein Zeitheld hört auch beim Sprechen zu. Du kannst ihn jederzeit unterbrechen.", en: "Start once and speak in German or English. Your Time Hero listens while speaking. You can interrupt at any time.", ru: "Запустите один раз и говорите по-русски. Герой времени слушает, даже когда говорит сам. Его можно перебить в любой момент."))
                            .font(.footnote)
                        Button {
                            connectionCheckRequest = UUID()
                        } label: {
                            HStack {
                                Label(copy(de: "Verbindung prüfen", en: "Check connection", ru: "Проверить соединение"),
                                      systemImage: "network")
                                if preferences.connectionCheck == .checking { ProgressView() }
                            }
                        }
                        .disabled(!preferences.canCheckVoiceConnection || preferences.connectionCheck == .checking)
                        .accessibilityIdentifier("live-connection-check")

                        switch preferences.connectionCheck {
                        case .connected:
                            Label(preferences.cloudVoiceMode == .managedAccount
                                  ? copy(de: "Kontozugang geprüft. Live-Verbindung und Audio werden beim Start geprüft.", en: "Account access checked. Live connection and audio are checked when you start.", ru: "Доступ к аккаунту проверен. Живое соединение и звук проверяются при запуске.")
                                  : copy(de: "Live-Verbindung geprüft. Audio beim Gesprächsstart prüfen.", en: "Live connection checked. Check audio when starting the conversation.", ru: "Живое соединение проверено. Звук проверяется в начале разговора."),
                                  systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                                .accessibilityIdentifier("live-connection-success")
                        case let .failed(failure):
                            Text(failure.localizedMessage(language: preferences.language))
                                .foregroundStyle(.orange)
                                .accessibilityIdentifier("live-connection-error")
                        case .checking:
                            Text(copy(de: "Dein Zeitheld wird verbunden …", en: "Connecting to your Time Hero…", ru: "Подключаемся к Герою времени…"))
                        case .idle:
                            Text(copy(de: "Mit Apple anmelden oder einen eigenen API-Key hinzufügen. Danach die Sprachfunktion unter Datenschutz und Berechtigungen erlauben und die Verbindung prüfen.",
                                      en: "Sign in with Apple or add your own API key. Then allow voice under Privacy and permissions and check the connection.", ru: "Войдите через Apple или добавьте свой API-ключ. Затем разрешите голос в разделе «Конфиденциальность и разрешения» и проверьте соединение."))
                        }
                    } header: {
                        Text(copy(de: "Bereit zum Sprechen", en: "Ready to talk", ru: "Готово к разговору"))
                    } footer: {
                        Text(copy(de: "Dieser Test prüft den Zugang, ohne das Mikrofon einzuschalten. Mit Elternkonto verbraucht er keine Testminuten. Danach: Fertig → Sprich mit deinem Zeithelden. Das Mikrofon beim ersten Start erlauben. Mit dem roten Stopp-Knopf beendest du das Gespräch.",
                                  en: "This checks access without turning on the microphone. With a parent account it does not use trial minutes. Then: Done → Talk to your Time Hero. Allow microphone access the first time. The red stop button ends the conversation.", ru: "Проверка доступа проходит без включения микрофона. С родительским аккаунтом пробные минуты не расходуются. Затем: «Готово» → «Поговорить с Героем времени». В первый раз разрешите доступ к микрофону. Красная кнопка «Стоп» завершает разговор."))
                    }

                    Section {
                        if preferences.connectionHistory.entries.isEmpty {
                            Text(copy(de: "Noch keine Verbindungsberichte.", en: "No connection reports yet.", ru: "Отчётов о соединении пока нет."))
                                .foregroundStyle(.secondary)
                        } else {
                            ShareLink(item: preferences.connectionHistory.report) {
                                Label(copy(de: "Verbindungsbericht teilen", en: "Share connection report", ru: "Поделиться отчётом о соединении"), systemImage: "square.and.arrow.up")
                            }
                            .accessibilityIdentifier("share-connection-report")
                            DisclosureGroup(copy(de: "Letzte Versuche", en: "Recent attempts", ru: "Последние попытки")) {
                                ForEach(preferences.connectionHistory.entries) { entry in
                                    Text(entry.supportLine)
                                        .font(.caption.monospaced())
                                        .textSelection(.enabled)
                                }
                            }
                            Button(copy(de: "Berichte löschen", en: "Clear reports", ru: "Очистить отчёты"), role: .destructive) {
                                preferences.connectionHistory.clear()
                            }
                            .accessibilityIdentifier("clear-connection-reports")
                        }
                    } header: {
                        Text(copy(de: "Verbindungsberichte", en: "Connection reports", ru: "Отчёты о соединении"))
                    } footer: {
                        Text(copy(de: "Die letzten 40 Einträge bleiben bis zu 7 Tage auf diesem Gerät, auch nach einem Neustart. Gespeichert werden Zeitpunkt, App-Version, Verbindungsart und Fehlercodes. Keine Stimmen, Gesprächsinhalte oder Zugangsdaten. Teilen erfolgt nur durch dich.", en: "The latest 40 entries stay on this device for up to 7 days, including after a restart. They contain time, app version, connection type and error codes. No voices, conversation content or credentials. You choose whether to share them.", ru: "Последние 40 записей хранятся на этом устройстве до 7 дней, в том числе после перезапуска. В них есть время, версия приложения, тип соединения и коды ошибок. Никаких голосов, содержания разговоров или учётных данных. Делиться ими или нет — решаете вы."))
                    }

                    if preferences.cloudVoiceMode == .managedBroker {
                        Section {
                            Text(copy(de: "Dein bisheriger Token-Server verwendet die ältere Sprachverbindung. Für diese private Live-Version bitte den eigenen API-Key verwenden.", en: "Your saved token server uses the older voice connection. Use your own API key for this private Live version.", ru: "Ваш сохранённый токен-сервер использует старое голосовое соединение. Для этой закрытой Live-версии используйте свой API-ключ."))
                            Button(copy(de: "Eigenen API-Key verwenden", en: "Use my API key", ru: "Использовать мой API-ключ")) {
                                preferences.selectCloudVoiceMode(.parentKey)
                            }
                        }
                    }

                    Section {
                        Button(
                            copy(de: "Lokale Heldenbilder löschen", en: "Delete local hero pictures", ru: "Удалить локальные картинки героев"),
                            role: .destructive
                        ) {
                            showingDeleteHeroConfirmation = true
                        }
                    } header: {
                        Text(copy(de: "Gerätedaten", en: "On-device data", ru: "Данные на устройстве"))
                    } footer: {
                        Text(copy(
                            de: "Erstellte Heldenbilder bleiben auf diesem Gerät, bis sie hier gelöscht werden.",
                            en: "Generated hero pictures stay on this device until they are deleted here.", ru: "Созданные картинки героев хранятся на этом устройстве, пока вы не удалите их здесь."
                        ))
                    }
                }

                Section(copy(de: "Rechtliches & Datenschutz", en: "Legal & privacy", ru: "Правовая информация и конфиденциальность")) {
                    NavigationLink(copy(de: "Nutzungsbedingungen der Beta", en: "Beta terms of use", ru: "Условия использования беты")) {
                        SupervisedUseTermsView(language: preferences.language)
                    }
                    NavigationLink(copy(de: "Datenschutz dieser App", en: "This app's privacy policy", ru: "Политика конфиденциальности приложения")) {
                        AppPrivacyNoticeView(language: preferences.language)
                    }
                    if AppFeatures.isAIEnabled {
                        Link(
                            copy(de: "OpenAI Datenschutz", en: "OpenAI privacy policy", ru: "Политика конфиденциальности OpenAI"),
                            destination: URL(string: "https://openai.com/policies/privacy-policy/")!
                        )
                    }
                    Link(
                        copy(de: "Apple Datenschutz", en: "Apple privacy", ru: "Конфиденциальность Apple"),
                        destination: URL(string: "https://www.apple.com/legal/privacy/")!
                    )
                }

                if ProjectLinks.hasPublishedRepository {
                    Section {
                    Link(
                        destination: ProjectLinks.repository,
                        label: {
                            Label(
                                copy(de: "Quellcode auf GitHub", en: "Source code on GitHub", ru: "Исходный код на GitHub"),
                                systemImage: "chevron.left.forwardslash.chevron.right"
                            )
                        }
                    )
                    Link(
                        destination: ProjectLinks.issueTracker,
                        label: {
                            Label(
                                copy(de: "Problem auf GitHub melden", en: "Report an issue on GitHub", ru: "Сообщить о проблеме на GitHub"),
                                systemImage: "exclamationmark.bubble"
                            )
                        }
                    )
                    .accessibilityIdentifier("report-issue-link")
                    Link(
                        destination: ProjectLinks.privateSecurityReport,
                        label: {
                            Label(
                                copy(de: "Sicherheitsproblem privat melden", en: "Report a security issue privately", ru: "Сообщить об уязвимости конфиденциально"),
                                systemImage: "lock.shield"
                            )
                        }
                    )
                } header: {
                    Text(copy(de: "Open Source & Hilfe", en: "Open source & help", ru: "Открытый код и помощь"))
                } footer: {
                    Text(copy(
                        de: "WatchLearn ist ein Open-Source-Experiment. GitHub-Issues sind öffentlich. Dort niemals API-Keys, Namen, Sprachaufnahmen oder andere Daten eines Kindes einfügen. Sicherheitslücken bitte nur über die private Meldung senden.",
                        en: "WatchLearn is an open-source experiment. GitHub issues are public. Never include API keys, names, voice recordings, or other child data. Please use the private report for security vulnerabilities.", ru: "WatchLearn — экспериментальный проект с открытым кодом. Задачи (issues) на GitHub публичны. Никогда не указывайте там API-ключи, имена, записи голоса или другие данные ребёнка. Об уязвимостях сообщайте через закрытую форму."
                    ))
                }
                }

                Section {
                    LabeledContent(copy(de: "App-Version", en: "App version", ru: "Версия приложения")) {
                        Text(versionDescription)
                            .monospacedDigit()
                    }
                }
            }
            .task(id: connectionCheckRequest) {
                guard connectionCheckRequest != nil else { return }
                await preferences.checkVoiceConnection()
            }
            .onDisappear {
                apiKeyDraft = ""
                preferences.invalidateConnectionCheck()
            }
            .navigationTitle(copy(de: "Einstellungen", en: "Settings", ru: "Настройки"))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(copy(de: "Fertig", en: "Done", ru: "Готово"), action: onDone)
                        .accessibilityIdentifier("settings-done-button")
                }
            }
            .confirmationDialog(
                copy(de: "Alle lokalen Heldenbilder löschen?", en: "Delete all local hero pictures?", ru: "Удалить все локальные картинки героев?"),
                isPresented: $showingDeleteHeroConfirmation,
                titleVisibility: .visible
            ) {
                Button(
                    copy(de: "Bilder endgültig löschen", en: "Delete pictures", ru: "Удалить картинки"),
                    role: .destructive,
                    action: deleteLocalHeroImages
                )
                Button(copy(de: "Abbrechen", en: "Cancel", ru: "Отмена"), role: .cancel) {}
            } message: {
                Text(copy(
                    de: "Die erstellten Bilder und der gewählte Uhren-Hintergrund werden von diesem Gerät entfernt.",
                    en: "Generated pictures and the selected clock background will be removed from this device.", ru: "Созданные картинки и выбранный фон часов будут удалены с этого устройства."
                ))
            }
            .alert(copy(de: "Einstellung nicht gespeichert", en: "Setting not saved", ru: "Настройка не сохранена"), isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { errorMessage = nil }
            } message: {
                Text(errorMessage ?? "")
            }
        }
        // Keep presentation ownership outside Form's lazily recycled sections.
        .sheet(item: $activeSheet, onDismiss: {
            guard signInAfterAgreement else { return }
            signInAfterAgreement = false
            Task { await signInWithApple() }
        }) { sheet in
            switch sheet {
            case .agreement: ParentAgreementView(preferences: preferences)
            case .signInAgreement:
                ParentAgreementView(preferences: preferences, onConfirmed: { signInAfterAgreement = true })
            case .accountDeletion: ParentAccountDeletionView(preferences: preferences)
            }
        }
    }

    private func beginSignIn() {
        preferences.selectCloudVoiceMode(.managedAccount)
        if preferences.hasCurrentAgreement {
            Task { await signInWithApple() }
        } else {
            activeSheet = .signInAgreement
        }
    }

    private func signInWithApple() async {
        let account = ParentAccount.shared
        let request = ASAuthorizationAppleIDProvider().createRequest()
        guard account.prepare(request, agreement: preferences.agreementAcceptance?.document) else { return }
        do {
            let result = try await authorizationController.performRequest(request)
            guard case let .appleID(credential) = result else { throw ManagedAccountError.invalidSignIn }
            await account.completeApple(.success(credential))
        } catch {
            await account.completeApple(.failure(error))
        }
        if account.signedIn, let document = preferences.agreementAcceptance?.document {
            preferences.recordAgreement(document, accountID: account.accountID, receipt: account.allowance?.consent)
        }
    }

    private var onlineAccessSection: some View {
        Section {
            Picker(copy(de: "Online-Zugang", en: "Online access", ru: "Онлайн-доступ"), selection: Binding(
                get: { preferences.cloudVoiceMode },
                set: { mode in
                    preferences.selectCloudVoiceMode(mode)
                    showingPrivateKey = mode == .parentKey
                }
            )) {
                Text(copy(de: "5 Gratisminuten", en: "5 free minutes", ru: "5 бесплатных минут")).tag(CloudVoiceMode.managedAccount)
                Text(copy(de: "Eigener API-Key", en: "Own API key", ru: "Свой API-ключ")).tag(CloudVoiceMode.parentKey)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("online-access-picker")
            if preferences.cloudVoiceMode == .parentKey {
                Text(copy(de: "Du verwendest deinen eigenen OpenAI-Zugang. Die 5 Gratisminuten des Elternkontos werden dabei nicht verbraucht.", en: "You are using your own OpenAI access. This does not spend your parent account’s 5 free minutes.", ru: "Вы используете свой доступ к OpenAI. 5 бесплатных минут родительского аккаунта при этом не расходуются."))
            } else {
                Text(copy(de: "Einmalig 5 Minuten kostenlos nach Apple-Anmeldung. Danach kannst du mit einem eigenen API-Key weitermachen. Keine automatische Zahlung.", en: "Get 5 free minutes once after Apple sign-in. Afterwards, you can continue with your own API key. No automatic charges.", ru: "Получите 5 бесплатных минут один раз после входа через Apple. Потом можно продолжить со своим API-ключом. Автоматических списаний нет."))
            }
        } header: {
            Text(copy(de: "Gratis testen oder eigenen Key nutzen", en: "Try free or bring your own key", ru: "Попробовать бесплатно или со своим ключом"))
        } footer: {
            Text(copy(de: "WatchLearn ist ein Open-Source-Experiment. Offline üben bleibt kostenlos und ohne Anmeldung möglich.", en: "WatchLearn is an open-source experiment. Offline practice stays free and needs no sign-in.", ru: "WatchLearn — экспериментальный проект с открытым кодом. Офлайн-тренировка остаётся бесплатной и не требует входа."))
        }
    }

    @ViewBuilder
    private var privateKeySection: some View {
        Section {
            Button {
                showingPrivateKey.toggle()
            } label: {
                HStack {
                    Text(copy(de: "Eigenen API-Key hinzufügen", en: "Add your own API key", ru: "Добавить свой API-ключ"))
                    Spacer()
                    Image(systemName: showingPrivateKey ? "chevron.up" : "chevron.down")
                }
            }
            .accessibilityIdentifier("private-key-disclosure")
        }
        if showingPrivateKey {
        Section {
            LabeledContent(copy(de: "API-Endpunkt", en: "API endpoint", ru: "Адрес API"), value: "api.openai.com/v1")
            SecureField(copy(de: "OpenAI API-Key", en: "OpenAI API key", ru: "API-ключ OpenAI"), text: $apiKeyDraft)
                .focused($apiKeyFocused)
                .textContentType(.password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .privacySensitive()
                .accessibilityIdentifier("api-key-field")

            Button(preferences.hasStoredAPIKey
                   ? copy(de: "Key ersetzen", en: "Replace key", ru: "Заменить ключ")
                   : copy(de: "Key speichern und verwenden", en: "Save and use key", ru: "Сохранить и использовать ключ")) {
                storeAPIKey()
            }
            .disabled(apiKeyDraft.isEmpty)
            .accessibilityIdentifier("api-key-save")

            if preferences.hasStoredAPIKey {
                Label(
                    copy(de: "Im iOS-Schlüsselbund gespeichert", en: "Stored in iOS Keychain", ru: "Хранится в связке ключей iOS"),
                    systemImage: "lock.shield.fill"
                )
                .foregroundStyle(.green)

                Button(copy(de: "Key löschen", en: "Delete key", ru: "Удалить ключ"), role: .destructive) {
                    deleteAPIKey()
                }
                .accessibilityIdentifier("api-key-delete")
            }

            Link(
                copy(de: "OpenAI API-Key erstellen", en: "Create an OpenAI API key", ru: "Создать API-ключ OpenAI"),
                destination: URL(string: "https://platform.openai.com/api-keys")!
            )
            Link(
                copy(de: "API-Guthaben und Kosten verwalten", en: "Manage API credits and billing", ru: "Кредиты API и оплата"),
                destination: URL(string: "https://platform.openai.com/settings/organization/billing/overview")!
            )
        } header: {
            Text(copy(de: "Dein OpenAI-Zugang", en: "Your OpenAI access", ru: "Ваш доступ к OpenAI"))
        } footer: {
            Text(copy(
                de: "Keine Apple-Anmeldung nötig. Dein Key bleibt im geschützten Schlüsselbund dieses Geräts und geht nur direkt an OpenAI. Einmal pro Gerät eingeben. OpenAI rechnet die Nutzung separat ab; sie ist nicht Teil der 5 Gratisminuten. Erlaube danach die gewünschten Funktionen unter Datenschutz und Berechtigungen.",
                en: "No Apple sign-in needed. Your key stays in this device’s protected Keychain and is sent directly to OpenAI only. Enter it once per device. OpenAI bills this usage separately; it is not part of the 5 free minutes. Then allow your chosen features under Privacy and permissions.", ru: "Вход через Apple не нужен. Ключ хранится в защищённой связке ключей этого устройства и отправляется только напрямую в OpenAI. Введите его один раз на каждом устройстве. OpenAI выставляет счёт за это использование отдельно; оно не входит в 5 бесплатных минут. Затем разрешите нужные функции в разделе «Конфиденциальность и разрешения»."
            ))
        }

        }
    }

    private func copy(de: String, en: String, ru: String) -> String {
        preferences.language.pick(de: de, en: en, ru: ru)
    }

    private func withdrawAgreement() {
        preferences.clearAgreement() // Stops local capture immediately, including while offline.
        withdrawalMessage = nil
        guard ParentAccount.shared.signedIn else {
            withdrawalMessage = copy(de: "Online-Berechtigungen auf diesem Gerät widerrufen.", en: "Online permissions withdrawn on this device.", ru: "Онлайн-разрешения отозваны на этом устройстве.")
            return
        }
        withdrawingAgreement = true
        Task {
            defer { withdrawingAgreement = false }
            do {
                let response = try await ParentAccount.shared.withdrawAgreement()
                withdrawalMessage = response.cleanupPending
                    ? copy(de: "Widerruf gespeichert. Eine bereits gestartete Anfrage wird noch beendet.", en: "Withdrawal saved. A request already in progress is still being closed.", ru: "Отзыв сохранён. Уже идущий запрос ещё завершается.")
                    : copy(de: "Online-Berechtigungen für dieses Elternkonto widerrufen.", en: "Online permissions withdrawn for this parent account.", ru: "Онлайн-разрешения отозваны для этого родительского аккаунта.")
            } catch {
                withdrawalMessage = copy(de: "Auf diesem Gerät aus. Der Server hat den Widerruf noch nicht bestätigt. Bitte mit Internetverbindung erneut widerrufen.", en: "Off on this device. The server has not confirmed withdrawal yet. Please retry when connected to the internet.", ru: "На этом устройстве выключено. Сервер ещё не подтвердил отзыв. Повторите, когда будет подключение к интернету.")
            }
        }
    }

    private var versionDescription: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "–"
        return "\(version) (\(build))"
    }

    private var onlineSetupStatus: (message: String, symbol: String, color: Color) {
        if preferences.cloudVoiceMode == .managedAccount {
            return (ParentAccount.shared.signedIn ? copy(de: "Elternkonto verbunden", en: "Parent account connected", ru: "Родительский аккаунт подключён") : copy(de: "Bitte mit Apple anmelden", en: "Please sign in with Apple", ru: "Войдите через Apple"), "person.crop.circle", .indigo)
        }
        let directVoiceNeedsKey = preferences.hasCloudVoiceConsent
            && preferences.cloudVoiceMode != .managedBroker
        let enabledFeatureNeedsKey = preferences.hasHeroGenerationConsent || directVoiceNeedsKey

        if enabledFeatureNeedsKey && !preferences.hasStoredAPIKey {
            return (
                copy(de: "Bitte unten einen OpenAI API-Key speichern", en: "Store an OpenAI API key below", ru: "Сохраните API-ключ OpenAI ниже"),
                "exclamationmark.triangle.fill",
                .orange
            )
        }

        if preferences.hasCloudVoiceConsent,
           preferences.cloudVoiceMode == .managedBroker,
           (try? preferences.validatedBrokerURL()) == nil {
            return (
                copy(de: "Bitte den eigenen Token-Server eintragen", en: "Enter your token-server URL", ru: "Введите URL вашего токен-сервера"),
                "exclamationmark.triangle.fill",
                .orange
            )
        }

        return (
            copy(
                de: "Einstellungen gespeichert; Verbindung wird beim Start geprüft",
                en: "Settings saved; connection is checked when a feature starts", ru: "Настройки сохранены; соединение проверяется при запуске функции"
            ),
            "checkmark.shield.fill",
            .green
        )
    }

    private func storeAPIKey() {
        do {
            try preferences.storeAPIKey(apiKeyDraft)
            apiKeyFocused = false
            // This explicit action selects the own-key route;
            // cloud-feature consent remains a separate opt-in.
            preferences.selectCloudVoiceMode(.parentKey)
            apiKeyDraft = ""
        } catch {
            errorMessage = keychainMessage(for: error)
        }
    }

    private func deleteAPIKey() {
        do {
            try preferences.deleteAPIKey()
        } catch {
            errorMessage = keychainMessage(for: error)
        }
    }

    private func keychainMessage(for error: Error) -> String {
        if case ParentSettingsError.invalidAPIKey = error {
            return copy(de: "Bitte den vollständigen OpenAI API-Key einfügen. Er beginnt mit sk-.", en: "Paste the complete OpenAI API key. It starts with sk-.", ru: "Вставьте полный API-ключ OpenAI. Он начинается с sk-.")
        }
        if case SecureStoreError.unexpectedStatus(let status) = error, status == errSecMissingEntitlement {
            return copy(de: "Dieser Installation fehlt die Schlüsselbund-Berechtigung. Bitte die neueste signierte App installieren. [KEYCHAIN-SIGNING]", en: "This installation is missing its Keychain permission. Install the latest signed app. [KEYCHAIN-SIGNING]", ru: "У этой установки нет разрешения на связку ключей. Установите последнюю подписанную версию приложения. [KEYCHAIN-SIGNING]")
        }
        return copy(de: "Der iOS-Schlüsselbund ist gerade nicht verfügbar. Bitte erneut versuchen. [KEYCHAIN-STORE]", en: "The iOS Keychain is currently unavailable. Please try again. [KEYCHAIN-STORE]", ru: "Связка ключей iOS сейчас недоступна. Попробуйте ещё раз. [KEYCHAIN-STORE]")
    }

    private func deleteLocalHeroImages() {
        Task {
            do {
                NotificationCenter.default.post(
                    name: .generatedHeroImagesWillDelete,
                    object: nil
                )
                try await generatedHeroImageStore.deleteAll()
                NotificationCenter.default.post(
                    name: .generatedHeroImagesDeleted,
                    object: nil
                )
            } catch {
                errorMessage = copy(
                    de: "Die Bilder konnten nicht gelöscht werden.",
                    en: "The pictures could not be deleted.", ru: "Не удалось удалить картинки."
                )
            }
        }
    }
}

struct AppPrivacyNoticeView: View {
    let language: InterfaceLanguage

    private var paragraphs: [String] {
        guard let url = Bundle.main.url(forResource: "PRIVACY", withExtension: "md"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return text.components(separatedBy: "\n\n").filter { !$0.isEmpty }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ParentPrivacySummary(language: language)
                if language != .english {
                    Text(language.pick(
                        de: "Die ausführlichen Datenschutzhinweise dieser Beta liegen derzeit auf Englisch vor.",
                        en: "",
                        ru: "Подробная политика конфиденциальности этой беты пока доступна только на английском."))
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    if paragraph.hasPrefix("#") {
                        Text(paragraph.drop(while: { $0 == "#" || $0 == " " }))
                            .font(.headline)
                    } else {
                        Text((try? AttributedString(markdown: paragraph.replacingOccurrences(of: "\n", with: " ")))
                             ?? AttributedString(paragraph))
                    }
                }
            }
            .textSelection(.enabled)
            .padding()
        }
        .navigationTitle(language.pick(de: "Datenschutz", en: "Privacy", ru: "Конфиденциальность"))
        .accessibilityIdentifier("app-privacy-notice")
    }
}

struct SupervisedUseTermsView: View {
    let language: InterfaceLanguage

    var body: some View {
        List {
            Section {
                Text(copy(de: "Stand: 11. September 2026. Diese Hinweise betreffen den aktuellen privaten Beta-Zugang.", en: "Updated 11 September 2026. These terms concern the current private beta access.", ru: "Обновлено 11 сентября 2026 года. Эти условия касаются текущего доступа к закрытой бете."))
                    .font(.footnote)
            }
            termsRow(icon: "person.fill",
                de: "Der bereitgestellte Beta- und Cloud-Zugang ist nur für persönliche, nicht kommerzielle Tests bestimmt. Rechte am Quellcode unter der MIT-Lizenz und Rechte aus Lizenzen Dritter bleiben unberührt.",
                en: "The provided beta and cloud access is for personal, non-commercial testing only. Rights to the source code under the MIT license and third-party licenses remain unchanged.", ru: "Предоставленный доступ к бете и облаку предназначен только для личного некоммерческого тестирования. Права на исходный код по лицензии MIT и права по лицензиям третьих лиц не затрагиваются.")
            termsRow(icon: "person.2.fill",
                de: "In dieser Beta sind Online-Funktionen nur für Tests durch Erwachsene mit erfundenen Inhalten freigegeben. Kinder können das Offline-Uhrentraining unter Aufsicht nutzen. Kinder-Audio darf erst nach geklärtem Datenschutz und Freigabe der erforderlichen Datenaufbewahrungseinstellungen verwendet werden.",
                en: "In this beta, online features are limited to adults testing fictional content. Children can use offline clock practice with supervision. Child audio must wait until the required privacy and data-retention settings are verified.", ru: "В этой бете онлайн-функции доступны только взрослым, тестирующим вымышленный контент. Дети могут пользоваться офлайн-тренировкой с часами под присмотром. Детский звук можно использовать только после проверки необходимых настроек конфиденциальности и хранения данных.")
            termsRow(icon: "sparkles",
                de: "Die KI kann Fehler machen oder unpassend antworten. Die Beta kann unterbrochen, geändert oder beendet werden. Es gibt keine Zusage für fehlerfreie Antworten, ständige Verfügbarkeit oder einen bestimmten Lernerfolg.",
                en: "AI can make mistakes or give unsuitable answers. The beta may be interrupted, changed or ended. Error-free answers, continuous availability and any particular learning outcome are not guaranteed.", ru: "ИИ может ошибаться или отвечать неподходяще. Бету могут прервать, изменить или завершить. Безошибочные ответы, постоянная доступность и какой-либо определённый результат обучения не гарантируются.")
            termsRow(icon: "doc.text",
                de: "Die Beta wird im vorhandenen Zustand und nach Verfügbarkeit bereitgestellt. Soweit gesetzlich zulässig, wird keine zusätzliche freiwillige Garantie übernommen. Zwingende gesetzliche Rechte und Gewährleistungsansprüche bleiben bestehen.",
                en: "The beta is provided as is and as available. To the extent permitted by law, no additional voluntary warranty is provided. Mandatory statutory rights and warranty claims remain unaffected.", ru: "Бета предоставляется «как есть» и «по мере доступности». В пределах, допустимых законом, никакие дополнительные добровольные гарантии не даются. Обязательные права, предусмотренные законом, и гарантийные требования сохраняются.")
            termsRow(icon: "shield.lefthalf.filled",
                de: "Diese Hinweise schließen keine zwingende Haftung aus, insbesondere nicht für Vorsatz, grobe Fahrlässigkeit oder Schäden an Leben, Körper oder Gesundheit. Datenschutzrechte werden nicht eingeschränkt.",
                en: "These terms do not exclude mandatory liability, including liability for intent, gross negligence or injury to life, body or health. They do not limit privacy rights.", ru: "Эти условия не исключают обязательную ответственность, в том числе за умысел, грубую неосторожность или вред жизни, телу и здоровью. Они не ограничивают права на защиту данных.")
            termsRow(icon: "waveform.and.mic",
                de: "Beim Gespräch mit deinem Zeithelden werden Audio und Gesprächsinhalte von OpenAI verarbeitet. Heldenideen und Bilder werden für Transkription, Moderation oder Bilderstellung verarbeitet. Keine echten Namen, Adressen, Schulen oder anderen privaten Informationen eingeben. Die Datenschutzhinweise erklären die Verarbeitung genauer.",
                en: "During a conversation with your Time Hero, OpenAI processes audio and conversation content. Hero ideas and images are processed for transcription, moderation or image generation. Do not enter real names, addresses, schools or other private information. The privacy notice explains the processing in more detail.", ru: "Во время разговора с Героем времени OpenAI обрабатывает звук и содержание разговора. Идеи героев и изображения обрабатываются для распознавания речи, модерации или создания картинок. Не вводите настоящие имена, адреса, школы и другую личную информацию. Подробнее об обработке — в политике конфиденциальности.")
            termsRow(icon: "creditcard",
                de: "Das Elternkonto bietet einmalig fünf Testminuten, gemeinsam für alle Geräte und Kinderprofile. Es gibt keine automatische Zahlung. Weitere Nutzungslimits können gelten. Alternativ kannst du einen eigenen API-Key verwenden; dessen Nutzung wird separat vom Anbieter abgerechnet.",
                en: "A parent account receives one five-minute trial shared across devices and child profiles. There are no automatic charges. Additional usage limits may apply. Alternatively, bring your own API key; the provider bills its usage separately.", ru: "Родительский аккаунт получает одно пробное использование на пять минут, общее для всех устройств и профилей детей. Автоматических списаний нет. Могут действовать дополнительные лимиты. Можно также использовать свой API-ключ; поставщик выставляет счёт за него отдельно.")
            termsRow(icon: "stop.circle",
                de: "Mit Stopp endet das Gespräch. In den Einstellungen können die Reise des ausgewählten Kindes zurückgesetzt, lokale Heldenbilder entfernt und das Elternkonto gelöscht werden. Diese Beta-Hinweise ersetzen weder Apples Bedingungen noch separate Open-Source-Lizenzen.",
                en: "Stop ends the conversation. Settings can reset the selected child's journey, remove local hero pictures and delete the parent account. These beta terms do not replace Apple's terms or separate open-source licenses.", ru: "Кнопка «Стоп» завершает разговор. В настройках можно сбросить путь выбранного ребёнка, удалить локальные картинки героев и удалить родительский аккаунт. Эти условия беты не заменяют условия Apple и отдельные лицензии открытого ПО.")
        }
        .accessibilityIdentifier("beta-terms-content")
        .navigationTitle(copy(de: "Beta-Nutzung", en: "Beta use", ru: "Использование беты"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func termsRow(icon: String, de: String, en: String, ru: String) -> some View {
        Label { Text(copy(de: de, en: en, ru: ru)) } icon: {
            Image(systemName: icon).foregroundStyle(.indigo)
        }
    }
    private func copy(de: String, en: String, ru: String) -> String { language.pick(de: de, en: en, ru: ru) }
}
