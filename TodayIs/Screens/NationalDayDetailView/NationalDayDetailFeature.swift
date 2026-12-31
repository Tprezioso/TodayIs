//
//  NationalDayDetailFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/24/23.
//

import SwiftUI
import ComposableArchitecture

@Reducer
struct NationalDayDomain {
    @ObservableState
    struct State: Equatable {
        var holiday: Holiday
        @Shared(.celebrations) var celebrations
        @Shared(.hasAskedForReview) var hasAskedForReview

        init(holiday: Holiday) {
            self.holiday = holiday
        }

        /// The most recent stamp for this holiday, from any year.
        var latestStamp: Celebration? {
            celebrations.last { $0.holidayID == holiday.id }
        }
    }

    enum Action {
        case didTapOtherHoliday(Holiday)
        case didTapStampButton
        case reviewDelayEnded
    }

    private enum CancelID { case review }

    @Dependency(\.date.now) var now
    @Dependency(\.calendar) var calendar
    @Dependency(\.continuousClock) var clock
    @Dependency(\.reviewClient) var reviewClient

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .didTapOtherHoliday(holiday):
                state.holiday = holiday
                return .cancel(id: CancelID.review)

            case .didTapStampButton:
                var gregorian = Calendar(identifier: .gregorian)
                gregorian.timeZone = calendar.timeZone
                let stamp = Celebration(holidayID: state.holiday.id, on: now, calendar: gregorian)
                state.$celebrations.withLock { celebrations in
                    if celebrations.contains(where: { $0.id == stamp.id }) {
                        celebrations.removeAll { $0.id == stamp.id }
                    } else {
                        celebrations.append(stamp)
                    }
                }

                // Ask once, right after someone celebrates. Never on a day of remembrance.
                guard
                    state.latestStamp == stamp,
                    state.celebrations.count >= ReviewClient.stampsNeeded,
                    !state.hasAskedForReview,
                    state.holiday.isSolemn != true
                else { return .cancel(id: CancelID.review) }
                return .run { send in
                    // Let the stamp land first.
                    try await clock.sleep(for: .seconds(2))
                    await send(.reviewDelayEnded)
                }
                .cancellable(id: CancelID.review, cancelInFlight: true)

            case .reviewDelayEnded:
                state.$hasAskedForReview.withLock { $0 = true }
                return .run { _ in await reviewClient.request() }
            }
        }
    }
}

struct NationalDayDetailFeature: View {
    let store: StoreOf<NationalDayDomain>
    @State private var isSharing = false

    var body: some View {
        let details = HolidayDetails(holiday: store.holiday)
        let isStampedToday = details.isToday && store.latestStamp?.year == details.year

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HolidayArtwork(holiday: store.holiday)
                    .frame(height: 200)
                    .overlay(alignment: .bottomTrailing) {
                        if let stamp = store.latestStamp {
                            InkStamp(text: store.holiday.stampTitle, date: stamp.dateText)
                                .padding(20)
                                .transition(.scale(scale: 2.5).combined(with: .opacity))
                        }
                    }

                // In the page rather than the bar, which cuts long names short.
                VStack(alignment: .leading, spacing: 6) {
                    Text(store.holiday.name)
                        .font(.largeTitle)
                        .bold()
                        .accessibilityAddTraits(.isHeader)
                    Text(store.holiday.description)
                        .font(.title3)
                }

                HolidayDateRow(details: details)

                VStack(alignment: .leading, spacing: 10) {
                    Label(
                        store.holiday.celebrationTitle,
                        systemImage: store.holiday.isSolemn == true ? "heart.fill" : "party.popper.fill"
                    )
                        .font(.headline)
                        .foregroundStyle(Color.accentColor)
                    Text(store.holiday.celebration)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))

                if details.isToday {
                    Button {
                        store.send(.didTapStampButton, animation: .spring(duration: 0.3, bounce: 0.4))
                    } label: {
                        Label(
                            isStampedToday ? "In Your Scrapbook" : store.holiday.stampButtonTitle,
                            systemImage: isStampedToday ? "checkmark.seal.fill" : "seal"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(isStampedToday ? Color.accentColor : .white)
                        .background(
                            Color.accentColor.opacity(isStampedToday ? 0.15 : 1),
                            in: .rect(cornerRadius: 10)
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(isStampedToday ? "Removes the stamp" : "Adds a stamp to your scrapbook")
                } else {
                    Label(
                        "Come back on \(HolidayDetails.format(details.date, "MMMM d")) to stamp this one.",
                        systemImage: "seal"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                }

                if let fact = store.holiday.fact {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Did You Know?", systemImage: "lightbulb.fill")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                        Text(fact)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
                }

                if !details.others.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Also on This Day")
                            .font(.headline)
                        ScrollView(.horizontal) {
                            HStack(spacing: 12) {
                                ForEach(details.others) { holiday in
                                    Button {
                                        store.send(.didTapOtherHoliday(holiday))
                                    } label: {
                                        OtherHolidayCard(holiday: holiday)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                        .scrollClipDisabled()
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Coming Up")
                        .font(.headline)
                    ForEach(details.later, id: \.self) { date in
                        HStack {
                            Text(HolidayDetails.format(date, "EEEE, MMMM d"))
                            Spacer()
                            Text(HolidayDetails.format(date, "yyyy"))
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
            }
            .padding(.horizontal)
            .padding(.bottom)
            // Keeps lines a comfortable length on iPad.
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        // Start back at the top when another holiday is picked.
        .id(store.holiday.id)
        .foregroundStyle(Color.primary)
        .sensoryFeedback(.success, trigger: isStampedToday) { _, isStamped in isStamped }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Share", systemImage: "square.and.arrow.up") { isSharing = true }
            }
        }
        .sheet(isPresented: $isSharing) {
            ShareCardPicker(holiday: store.holiday, date: details.date)
                .tint(.red)
        }
    }
}

/// Everything on the detail screen that depends on today's date.
struct HolidayDetails: Equatable {
    var date: Date
    var countdown: String
    var isToday: Bool
    var rule: String?
    var year: Int
    /// The other holidays on that same day.
    var others: [Holiday]
    /// The next few times after `date`.
    var later: [Date]

    init(holiday: Holiday, now: Date = Date(), calendar: Calendar = .localGregorian, store: HolidayStore = .bundled) {
        let dates = holiday.date.upcoming(4, from: now, calendar: calendar)
        date = dates.first ?? now
        later = Array(dates.dropFirst())
        rule = holiday.date.rule
        year = calendar.component(.year, from: date)
        others = store.holidays(on: date, timeZone: calendar.timeZone).filter { $0.id != holiday.id }

        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: date).day ?? 0
        isToday = days <= 0
        countdown = switch days {
        case ...0: "Today"
        case 1: "Tomorrow"
        default: "In \(days) days"
        }
    }

    /// The holidays are written in English, so their dates are too.
    static func format(_ date: Date, _ format: String) -> String {
        let formatter = DateFormatter()
        formatter.calendar = .localGregorian
        formatter.locale = Locale(identifier: "en_US")
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}

extension Calendar {
    static var localGregorian: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }
}

private struct HolidayDateRow: View {
    let details: HolidayDetails

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "calendar")
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(HolidayDetails.format(details.date, "EEEE, MMMM d"))
                    .font(.headline)
                if let rule = details.rule {
                    Text(rule)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text(details.countdown)
                .font(.subheadline)
                .bold()
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.accentColor, in: .capsule)
        }
        .padding()
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}

private struct OtherHolidayCard: View {
    let holiday: Holiday

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(holiday.emoji)
                .font(.largeTitle)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Text(holiday.name)
                .font(.subheadline)
                .bold()
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        }
        .foregroundStyle(.white)
        .padding(12)
        .frame(width: 150, alignment: .leading)
        .frame(minHeight: 130)
        .background(holiday.gradient, in: .rect(cornerRadius: 10))
    }
}

#Preview {
    NavigationStack {
        NationalDayDetailFeature(store: .init(initialState: .init(holiday: Holiday.samples[0])) {
            NationalDayDomain()
        })
    }
}
