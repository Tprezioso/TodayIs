//
//  NationalDayDetailFeature.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 10/24/23.
//

import SwiftUI
import ComposableArchitecture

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

                PinButtons(holiday: store.holiday)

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
