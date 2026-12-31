//
//  MoreView.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 5/29/21.
//

import ComposableArchitecture
import SwiftUI

struct MoreView: View {
    let reminderStore: StoreOf<ReminderFeature>

    var body: some View {
        List {
            NavigationLink("Today Is Plus") {
                PlusView(store: Store(initialState: PlusFeature.State()) { PlusFeature() })
            }
            NavigationLink("My Holidays") {
                CustomHolidaysView(store: Store(initialState: CustomHolidaysFeature.State()) { CustomHolidaysFeature() })
            }
            NavigationLink("Morning Reminder", destination: ReminderView(store: reminderStore))
            NavigationLink("Change Icon", destination: IconView())
            NavigationLink("Tip Jar") {
                TipView(store: Store(initialState: TipFeature.State()) { TipFeature() })
            }
            NavigationLink("Developer", destination: DeveloperView())
        }.listStyle(InsetGroupedListStyle())
    }
}

struct MoreView_Previews: PreviewProvider {
    static var previews: some View {
        MoreView(reminderStore: Store(initialState: ReminderFeature.State()) { ReminderFeature() })
    }
}
