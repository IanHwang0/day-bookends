import AppKit
import SwiftUI
import UniformTypeIdentifiers
import DayBookendsCore

/// Settings for both moments. Each line says what it does, so the settings
/// double as the explanation of the feature.
public struct DayBookendsSettingsView: View {
    @ObservedObject private var settings: DayBookendsSettings
    @ObservedObject private var controller: DayBookendsController
    @State private var newKeyword = ""
    @State private var keywordError: String?
    @State private var loginError = LaunchAtLogin.system.notice
    @State private var launchAtLogin = LaunchAtLogin.system.isOn

    @MainActor
    public init(controller: DayBookendsController) {
        self.controller = controller
        self.settings = controller.settings
    }

    public var body: some View {
        Form {
            Section {
                Toggle("하루 첫 잠금 해제 때 인사하기", isOn: $settings.morningEnabled)
                TextField("부르는 이름", text: $settings.ownerName, prompt: Text("sir, friend"))
                Toggle("ani-plan의 오늘 계획과 펫 보여 주기", isOn: $settings.showsAniPlan)
                Toggle("이 앱을 켤 때 ani-plan도 켜기", isOn: $settings.opensAniPlan)
                Toggle("잘 자 뒤에 얼마나 쉬었는지 보여 주기", isOn: $settings.showsRest)
                Toggle("오후·저녁엔 시간에 맞게 인사하기", isOn: $settings.timeAwareGreeting)
                Stepper(value: $settings.dayStartHour, in: 0...12) {
                    Text("하루가 시작되는 시각: \(Self.hourLabel(settings.dayStartHour))")
                }
                Toggle("차임 소리", isOn: $settings.chimeEnabled)
                if settings.chimeEnabled {
                    Slider(value: $settings.chimeVolume, in: 0...1) { Text("소리 크기") }
                }
                HStack {
                    Button("지금 미리 보기") { controller.previewMorning() }
                    Button("오늘 인사 기록 지우기") { controller.resetTodaysGreeting() }
                        .help("다음 잠금 해제 때 진짜 흐름을 다시 시험할 수 있어요")
                }
            } header: {
                Text("아침 인사")
            } footer: {
                Text(Self.dayStartNote(settings.dayStartHour))
            }

            Section {
                if settings.appsToLaunch.isEmpty {
                    Text("아직 없어요").foregroundStyle(.secondary)
                }
                ForEach(settings.appsToLaunch, id: \.self) { path in
                    HStack {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                            .resizable()
                            .frame(width: 18, height: 18)
                        Text(FileManager.default.displayName(atPath: path))
                        if !FileManager.default.fileExists(atPath: path) {
                            Text("찾을 수 없어요. 지우고 다시 추가해 주세요.")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                        Spacer()
                        Button(role: .destructive) {
                            settings.appsToLaunch.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("\(FileManager.default.displayName(atPath: path)) 지우기")
                    }
                }
                .onMove { from, to in settings.appsToLaunch.move(fromOffsets: from, toOffset: to) }
                Button("앱 추가…", action: chooseApps)
            } header: {
                Text("인사 뒤에 열 앱")
            } footer: {
                Text("위에서부터 순서대로 열려요. 이미 열려 있는 앱은 건너뛰어요.")
            }

            Section {
                Toggle("잘 시간에 노치로 알려 주기", isOn: $settings.bedtimeEnabled)
                if settings.bedtimeEnabled {
                    DatePicker("잘 시간", selection: bedtimeDate, displayedComponents: .hourAndMinute)
                }
                Picker("잘 자 뒤에", selection: $settings.nightAction) {
                    ForEach(NightAction.allCases) { action in
                        Text(action.title).tag(action)
                    }
                }
                Picker("듣는 언어", selection: $settings.listeningLocaleID) {
                    Text("한국어").tag("ko-KR")
                    Text("English").tag("en-US")
                }
                Stepper(value: $settings.confirmSeconds, in: 2...10) {
                    Text("취소할 수 있는 시간: \(settings.confirmSeconds)초")
                }
                HStack {
                    TextField("내 말 추가 (예: 꿀잠)", text: $newKeyword)
                        .onSubmit(addKeyword)
                    Button("추가", action: addKeyword)
                        .disabled(newKeyword.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .onChange(of: newKeyword) { _, text in
                    // Adding a word empties the field; keep quiet then too.
                    if !text.isEmpty { keywordError = nil }
                }
                if let keywordError {
                    Text(keywordError).font(.caption).foregroundStyle(.red)
                }
                ForEach(settings.extraKeywords, id: \.self) { word in
                    HStack {
                        Text(word)
                        Spacer()
                        Button(role: .destructive) {
                            settings.extraKeywords.removeAll { $0 == word }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("\(word) 지우기")
                    }
                }
                HStack {
                    Button("듣기 시험") { controller.startListening(dryRun: true) }
                        .help("말을 알아듣는지만 확인하고 잠들지 않아요")
                    Button("잘 자 화면 미리 보기") { controller.previewNight() }
                        .help("실제로 잠자기나 종료를 하지 않아요")
                }
                HStack {
                    Text("권한 열기").foregroundStyle(.secondary)
                    Button("마이크") { openPrivacyPane("Privacy_Microphone") }
                    Button("음성 인식") { openPrivacyPane("Privacy_SpeechRecognition") }
                    Button("자동화") { openPrivacyPane("Privacy_Automation") }
                }
                .buttonStyle(.link)
            } header: {
                Text("잘 자")
            } footer: {
                Text("노치의 달 버튼을 누를 때만 마이크가 켜지고, 음성은 이 맥 안에서만 처리해요. 허용을 거절했다면 위 버튼으로 다시 켤 수 있어요.")
            }

            Section {
                Toggle("로그인할 때 자동으로 켜기", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        // Also runs when a failure below flips the switch back.
                        // Without this check that second run hides the real error.
                        guard enabled != LaunchAtLogin.system.isOn else { return }
                        loginError = LaunchAtLogin.system.set(enabled)
                        launchAtLogin = LaunchAtLogin.system.isOn
                    }
                if let loginError {
                    Text(loginError).foregroundStyle(.red)
                }
            } footer: {
                Text("아침 인사가 뜨려면 앱이 켜져 있어야 해요.")
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 460, minHeight: 560)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            // The owner may be coming back from allowing it in System Settings.
            loginError = LaunchAtLogin.system.notice
            launchAtLogin = LaunchAtLogin.system.isOn
        }
    }

    private var bedtimeDate: Binding<Date> {
        Binding(get: { Self.date(minute: settings.bedtimeMinute) },
                set: { settings.bedtimeMinute = Self.minute(of: $0) })
    }

    /// A fixed winter day, so no clock change can shift the picker.
    static func date(minute: Int, calendar: Calendar = .current) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: minute / 60, minute: minute % 60)) ?? Date()
    }

    static func minute(of date: Date, calendar: Calendar = .current) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }

    static func hourLabel(_ hour: Int) -> String {
        switch hour {
        case 0: return "자정"
        case 12: return "낮 12시"
        default: return "오전 \(hour)시"
        }
    }

    static func dayStartNote(_ hour: Int) -> String {
        let skip = "아무 키나 누르면 바로 넘어가요."
        return hour == 0 ? skip : "\(hourLabel(hour)) 전에 잠금을 풀면 전날로 쳐요. " + skip
    }

    private func addKeyword() {
        let word = newKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !word.isEmpty else { return }
        if let problem = settings.matcher.problem(adding: word) {
            keywordError = Self.explain(problem)
            return
        }
        keywordError = nil
        settings.extraKeywords.append(word)
        newKeyword = ""
    }

    static func explain(_ problem: SleepIntentMatcher.WordProblem) -> String {
        switch problem {
        case .empty: return "글자가 있는 말을 적어 주세요."
        case .tooShort: return "한 글자는 다른 말에도 반응해요. 두 글자 이상으로 적어 주세요."
        case .negated: return "안 자겠다는 뜻이 들어 있어서 쓸 수 없어요."
        case .known: return "이미 알아듣는 말이에요."
        }
    }

    private func openPrivacyPane(_ anchor: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") else { return }
        NSWorkspace.shared.open(url)
    }

    private func chooseApps() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "추가"
        guard panel.runModal() == .OK else { return }
        for url in panel.urls where !settings.appsToLaunch.contains(url.path) {
            settings.appsToLaunch.append(url.path)
        }
    }
}
