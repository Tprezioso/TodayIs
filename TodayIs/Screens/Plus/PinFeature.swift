//
//  PinFeature.swift
//  TodayIs
//

import ComposableArchitecture
import SwiftUI

/// Counting down to a holiday, and hearing about it ahead of time.
@Reducer
struct PinFeature {
    @ObservableState
    struct State: Equatable {
        let holidayID: Holiday.ID
        var pin = HolidayPin()
        var isPlusPresented = false
        var isPermissionDenied = false
    }

    enum Action {
        case onAppear
        case countdownTapped
        case headsUpPicked(daysBefore: Int?)
        case permissionReceived(Bool)
        case plusPresented(Bool)
    }

    @Dependency(\.plusClient) var plusClient
    @Dependency(\.reminderClient) var reminderClient
    @Dependency(\.date.now) var now

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.pin = plusClient.data().pins[state.holidayID] ?? HolidayPin()
                return .none

            case .countdownTapped:
                guard plusClient.isOwned() || state.pin.isCountdown else {
                    state.isPlusPresented = true
                    return .none
                }
                state.pin.isCountdown.toggle()
                save(&state)
                return .none

            case let .headsUpPicked(daysBefore):
                guard plusClient.isOwned() || daysBefore == nil else {
                    state.isPlusPresented = true
                    return .none
                }
                state.pin.daysBefore = daysBefore
                state.isPermissionDenied = false
                guard daysBefore != nil else {
                    save(&state)
                    return .none
                }
                return .run { send in await send(.permissionReceived(reminderClient.requestPermission())) }

            case let .permissionReceived(isAllowed):
                state.isPermissionDenied = !isAllowed
                if !isAllowed { state.pin.daysBefore = nil }
                // Saving makes the app reschedule, now that notifications are allowed.
                save(&state)
                return .none

            case let .plusPresented(isPresented):
                state.isPlusPresented = isPresented
                return .none
            }
        }
    }

    private func save(_ state: inout State) {
        state.pin.changedAt = now
        let (id, pin) = (state.holidayID, state.pin)
        plusClient.update { $0.pins[id] = pin }
    }
}

struct PinButtons: View {
    @State private var store: StoreOf<PinFeature>

    init(holiday: Holiday) {
        _store = State(initialValue: Store(initialState: PinFeature.State(holidayID: holiday.id)) { PinFeature() })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Button { store.send(.countdownTapped) } label: {
                    label(
                        store.pin.isCountdown ? "Counting Down" : "Count Down",
                        store.pin.isCountdown ? "hourglass.circle.fill" : "hourglass",
                        isOn: store.pin.isCountdown
                    )
                }
                .accessibilityAddTraits(store.pin.isCountdown ? .isSelected : [])

                Menu {
                    Picker("Heads-Up", selection: Binding(
                        get: { store.pin.daysBefore }, set: { store.send(.headsUpPicked(daysBefore: $0)) }
                    )) {
                        Text("Off").tag(Int?.none)
                        ForEach([1, 3, 7], id: \.self) { Text(Self.title($0)).tag(Int?.some($0)) }
                    }
                } label: {
                    label(
                        store.pin.daysBefore.map(Self.title) ?? "Heads-Up",
                        store.pin.daysBefore == nil ? "bell.badge" : "bell.badge.fill",
                        isOn: store.pin.daysBefore != nil
                    )
                }
            }
            .buttonStyle(.plain)
            if store.isPermissionDenied {
                Text("Notifications are turned off for Today Is. Allow them in Settings, then try again.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear { store.send(.onAppear) }
        .sheet(isPresented: Binding(
            get: { store.isPlusPresented }, set: { store.send(.plusPresented($0)) }
        )) { PlusSheet() }
    }

    static func title(_ days: Int) -> String {
        switch days {
        case 1: "Day Before"
        case 7: "Week Before"
        default: "\(days) Days Before"
        }
    }

    private func label(_ title: String, _ image: String, isOn: Bool) -> some View {
        Label(title, systemImage: image)
            .font(.subheadline.bold())
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Color.accentColor)
            .background(Color.accentColor.opacity(isOn ? 0.25 : 0.1), in: .rect(cornerRadius: 10))
    }
}
