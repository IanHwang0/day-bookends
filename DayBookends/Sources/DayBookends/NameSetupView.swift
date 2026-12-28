import SwiftUI

/// First run: what the greeting calls the owner. It can change later in settings.
public struct NameSetupView: View {
    public static let suggestions = ["sir", "friend"]

    @ObservedObject private var settings: DayBookendsSettings
    @State private var name = ""
    private let onDone: () -> Void

    @MainActor
    public init(settings: DayBookendsSettings, onDone: @escaping () -> Void) {
        self.settings = settings
        self.onDone = onDone
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("뭐라고 불러 드릴까요?").font(.title2.bold())
            HStack {
                ForEach(Self.suggestions, id: \.self) { choice in
                    Button(choice) { name = choice }
                }
            }
            TextField("다른 이름", text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(save)
            Text(trimmed.isEmpty ? "이름은 설정에서 언제든 바꿀 수 있어요."
                 : "“Good morning, \(trimmed). What's up with today?”")
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("시작하기", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty)
            }
        }
        .padding(28)
        .frame(width: 400)
    }

    private func save() {
        guard !trimmed.isEmpty else { return }
        settings.ownerName = trimmed
        onDone()
    }
}
