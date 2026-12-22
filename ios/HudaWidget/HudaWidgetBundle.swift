import WidgetKit
import SwiftUI

@main
struct HudaWidgetBundle: WidgetBundle {
    var body: some Widget {
        HudaWidget()
        HudaPrayerWidget()
        HudaEarlyPrayerTimesWidget()
        HudaLatePrayerTimesWidget()
        HudaPrayerPathWidget()
        HudaPrayerAlmanacWidget()
        // A video being made (Lock Screen and Dynamic Island).
        if #available(iOSApplicationExtension 16.1, *) {
            HudaVideoLiveActivity()
        }
    }
}
