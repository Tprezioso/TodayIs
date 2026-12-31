//
//  HolidayWatchDetailView.swift
//  TodayIsWatchApp WatchKit Extension
//
//  Created by Thomas Prezioso Jr on 9/24/21.
//

import ComposableArchitecture
import SwiftUI

struct HolidayWatchDetailView: View {
    let store: StoreOf<NationalDayDomain>
    @State private var isSharing = false

    var body: some View {
        let holiday = store.holiday
        let details = HolidayDetails(holiday: holiday)
        let isStampedToday = details.isToday && store.latestStamp?.year == details.year

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(holiday.gradient)
                    .frame(height: 90)
                    .overlay { Text(holiday.emoji).font(.system(size: 54)).accessibilityHidden(true) }
                    .overlay(alignment: .bottomTrailing) {
                        if let stamp = store.latestStamp {
                            InkStamp(text: holiday.stampTitle, date: stamp.dateText)
                                // Measured before it's scaled down, so it needs its full width.
                                .fixedSize()
                                .scaleEffect(0.6, anchor: .bottomTrailing)
                                .padding(8)
                                .transition(.scale(scale: 2.5).combined(with: .opacity))
                        }
                    }

                VStack(alignment: .leading, spacing: 4) {
                    Text(holiday.name)
                        .font(.title3)
                        .bold()
                        .accessibilityAddTraits(.isHeader)
                    Text(holiday.description)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(details.countdown)
                        .font(.caption)
                        .bold()
                        .foregroundStyle(Color.accentColor)
                    Text(HolidayDetails.format(details.date, "EEEE, MMMM d"))
                        .font(.headline)
                    if let rule = details.rule {
                        Text(rule)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .modifier(DetailCard())
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 4) {
                    Label(
                        holiday.celebrationTitle,
                        systemImage: holiday.isSolemn == true ? "heart.fill" : "party.popper.fill"
                    )
                    .font(.headline)
                    .foregroundStyle(Color.accentColor)
                    Text(holiday.celebration)
                }
                .modifier(DetailCard())

                if details.isToday {
                    Button {
                        store.send(.didTapStampButton, animation: .spring(duration: 0.3, bounce: 0.4))
                    } label: {
                        Label(
                            isStampedToday ? "In Your Scrapbook" : holiday.stampButtonTitle,
                            systemImage: isStampedToday ? "checkmark.seal.fill" : "seal"
                        )
                        .font(.headline)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(isStampedToday ? Color.accentColor.opacity(0.35) : .accentColor)
                    .accessibilityHint(isStampedToday ? "Removes the stamp" : "Adds a stamp to your scrapbook")
                } else {
                    Label(
                        "Come back on \(HolidayDetails.format(details.date, "MMMM d")) to stamp this one.",
                        systemImage: "seal"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                if let fact = holiday.fact {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Did You Know?", systemImage: "lightbulb.fill")
                            .font(.headline)
                            .foregroundStyle(Color.accentColor)
                        Text(fact)
                    }
                    .modifier(DetailCard())
                }

                if !details.later.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Coming Up")
                            .font(.headline)
                        ForEach(details.later, id: \.self) { date in
                            Text(HolidayDetails.format(date, "EEE, MMM d, yyyy"))
                                .font(.caption)
                        }
                    }
                    .modifier(DetailCard())
                }

                if !details.others.isEmpty {
                    Text("Also on This Day")
                        .font(.headline)
                    ForEach(details.others) { other in
                        Button {
                            store.send(.didTapOtherHoliday(other))
                        } label: {
                            HolidayWatchRow(holiday: other)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(other.gradient, in: .rect(cornerRadius: 14))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        // Start back at the top when another holiday is picked.
        .id(holiday.id)
        .sensoryFeedback(.success, trigger: isStampedToday) { _, isStamped in isStamped }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Share", systemImage: "square.and.arrow.up") { isSharing = true }
            }
        }
        .sheet(isPresented: $isSharing) {
            ShareCardWatchPicker(holiday: holiday, date: details.date)
        }
    }
}

private struct DetailCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 14))
    }
}

#Preview {
    NavigationStack {
        HolidayWatchDetailView(store: .init(initialState: .init(holiday: Holiday.samples[0])) {
            NationalDayDomain()
        })
    }
}
