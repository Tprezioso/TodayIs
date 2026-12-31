//
//  ComplicationController.swift
//  TodayIsWatchApp WatchKit Extension
//
//  Created by Thomas Prezioso Jr on 9/10/21.
//

import ClockKit
import WidgetKit

/// The complications are widgets now (see TodayIsWatchWidget). This only swaps the old ones
/// already on someone's watch face for the new ones.
final class ComplicationController: NSObject, CLKComplicationDataSource, CLKComplicationWidgetMigrator {
    var widgetMigrator: any CLKComplicationWidgetMigrator { self }

    func getWidgetConfiguration(
        from complicationDescriptor: CLKComplicationDescriptor,
        completionHandler: @escaping (CLKComplicationWidgetMigrationConfiguration?) -> Void
    ) {
        completionHandler(
            CLKComplicationStaticWidgetMigrationConfiguration(
                kind: "TodayIsWatchWidget",
                extensionBundleIdentifier: "com.Swifttom.TodayIsWatchApp.watchkitapp.TodayIsWatchWidget"
            )
        )
    }

    func getCurrentTimelineEntry(
        for complication: CLKComplication,
        withHandler handler: @escaping (CLKComplicationTimelineEntry?) -> Void
    ) {
        handler(nil)
    }
}
