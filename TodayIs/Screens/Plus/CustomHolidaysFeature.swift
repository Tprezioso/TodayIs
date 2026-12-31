//
//  CustomHolidaysFeature.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

@Reducer
struct CustomHolidaysFeature {
    @ObservableState
    struct State: Equatable {
        var holidays: [CustomHoliday] = []
        /// The one being added or changed.
        var draft: CustomHoliday?
        var isPlusPresented = false
    }

    enum Action {
        case task
        case reload
        case addTapped
        case editTapped(CustomHoliday)
        case draftChanged(CustomHoliday?)
        case saveTapped
        case removed(CustomHoliday.ID)
        case plusPresented(Bool)
    }

    @Dependency(\.plusClient) var plusClient
    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar
    @Dependency(\.uuid) var uuid

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .task:
                state.holidays = plusClient.data().activeCustoms
                return .run { send in
                    for await _ in plusClient.changes() { await send(.reload) }
                }

            case .reload:
                state.holidays = plusClient.data().activeCustoms
                return .none

            case .addTapped:
                guard plusClient.canAddCustomHoliday() else {
                    state.isPlusPresented = true
                    return .none
                }
                var gregorian = Calendar(identifier: .gregorian)
                gregorian.timeZone = calendar.timeZone
                state.draft = CustomHoliday(
                    id: CustomHoliday.idPrefix + uuid().uuidString,
                    month: gregorian.component(.month, from: now),
                    day: gregorian.component(.day, from: now)
                )
                return .none

            case let .editTapped(holiday):
                state.draft = holiday
                return .none

            case let .draftChanged(draft):
                state.draft = draft
                return .none

            case .saveTapped:
                guard var draft = state.draft, draft.canSave else { return .none }
                draft.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
                draft.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
                draft.celebration = draft.celebration.trimmingCharacters(in: .whitespacesAndNewlines)
                draft.changedAt = now
                plusClient.update { [draft] in $0.customs[draft.id] = draft }
                state.draft = nil
                state.holidays = plusClient.data().activeCustoms
                return .none

            case let .removed(id):
                plusClient.update { [now] in
                    $0.customs[id]?.isRemoved = true
                    $0.customs[id]?.changedAt = now
                    if $0.pins[id] != nil { $0.pins[id] = HolidayPin(changedAt: now) }
                }
                state.holidays = plusClient.data().activeCustoms
                return .none

            case let .plusPresented(isPresented):
                state.isPlusPresented = isPresented
                return .none
            }
        }
    }
}

extension CustomHoliday {
    var canSave: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    static func days(in month: Int) -> Int { [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1] }
}

struct CustomHolidaysView: View {
    @Bindable var store: StoreOf<CustomHolidaysFeature>

    var body: some View {
        List {
            ForEach(store.holidays) { custom in
                Button { store.send(.editTapped(custom)) } label: {
                    HStack(spacing: 14) {
                        Text(custom.emoji).font(.largeTitle).accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(custom.name).font(.headline)
                            Text(custom.dateText).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .foregroundStyle(Color.primary)
            }
            .onDelete { offsets in
                for id in offsets.map({ store.holidays[$0].id }) { store.send(.removed(id), animation: .default) }
            }
        }
        .overlay {
            if store.holidays.isEmpty {
                ContentUnavailableView {
                    Label("Make Your Own Holiday", systemImage: "birthday.cake")
                } description: {
                    Text("Birthdays, anniversaries, Dad's Chili Day. Yours show up alongside the rest, every year.")
                } actions: {
                    Button("Add a Holiday") { store.send(.addTapped) }.buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle("My Holidays")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Add a Holiday", systemImage: "plus") { store.send(.addTapped) }
            }
        }
        .task { await store.send(.task).finish() }
        .sheet(item: $store.draft.sending(\.draftChanged)) { _ in
            CustomHolidayEditor(store: store).tint(.red)
        }
        .sheet(isPresented: $store.isPlusPresented.sending(\.plusPresented)) { PlusSheet() }
    }
}

private extension CustomHoliday {
    static let months: [String] = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        return calendar.monthSymbols
    }()

    var dateText: String { "\(Self.months[month - 1]) \(day)" }
}

private struct CustomHolidayEditor: View {
    let store: StoreOf<CustomHolidaysFeature>

    private static let emojis = [
        "🎉", "🎂", "💍", "❤️", "👶", "🐶", "🐱", "🏡", "🎓", "✈️", "🏖️", "🌶️", "🍕", "🍰", "☕️", "🎮", "⚽️", "🎸", "📚", "🌻",
    ]

    var body: some View {
        // Empty only while the sheet slides away.
        let draft = Binding(
            get: { store.draft ?? CustomHoliday() },
            set: { if store.draft != nil { store.send(.draftChanged($0)) } }
        )
        NavigationStack {
            Form {
                Section {
                    TextField("Name, such as Dad's Chili Day", text: draft.name)
                    HStack {
                        Picker("Month", selection: Binding(
                            get: { draft.wrappedValue.month },
                            set: { month in
                                var new = draft.wrappedValue
                                new.month = month
                                new.day = min(new.day, CustomHoliday.days(in: month))
                                draft.wrappedValue = new
                            }
                        )) {
                            ForEach(1...12, id: \.self) { Text(CustomHoliday.months[$0 - 1]).tag($0) }
                        }
                        Picker("Day", selection: draft.day) {
                            ForEach(1...CustomHoliday.days(in: draft.wrappedValue.month), id: \.self) { Text("\($0)").tag($0) }
                        }
                    }
                    .labelsHidden()
                } footer: {
                    if draft.wrappedValue.month == 2 && draft.wrappedValue.day == 29 {
                        Text("February 29 only comes around in leap years.")
                    } else {
                        Text("It comes around every year.")
                    }
                }

                Section("Emoji") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 48))], spacing: 8) {
                        ForEach(Self.emojis, id: \.self) { emoji in
                            Button { draft.wrappedValue.emoji = emoji } label: {
                                Text(emoji)
                                    .font(.title)
                                    .frame(width: 46, height: 46)
                                    .background(
                                        draft.wrappedValue.emoji == emoji ? Color.accentColor.opacity(0.25) : .clear,
                                        in: .circle
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(draft.wrappedValue.emoji == emoji ? .isSelected : [])
                        }
                    }
                    TextField("Or type your own", text: Binding(
                        get: { Self.emojis.contains(draft.wrappedValue.emoji) ? "" : draft.wrappedValue.emoji },
                        // Keep only the last emoji typed.
                        set: { text in
                            if let last = text.last(where: \.isEmoji) { draft.wrappedValue.emoji = String(last) }
                        }
                    ))
                }

                Section("Optional") {
                    TextField("What's it about?", text: draft.note, axis: .vertical)
                    TextField("How will you celebrate?", text: draft.celebration, axis: .vertical)
                }
            }
            .navigationTitle("Your Holiday")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { store.send(.draftChanged(nil)) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { store.send(.saveTapped) }.disabled(!draft.wrappedValue.canSave)
                }
            }
        }
    }
}

extension Character {
    /// Digits and # count as emoji to Unicode, so they need the second check.
    var isEmoji: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation || (first.properties.isEmoji && unicodeScalars.count > 1)
    }
}

#Preview {
    NavigationStack {
        CustomHolidaysView(store: Store(initialState: CustomHolidaysFeature.State()) { CustomHolidaysFeature() })
    }
}
