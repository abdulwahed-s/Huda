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
        if #available(iOSApplicationExtension 16.1, *) {
            HudaVideoLiveActivity()
        }
    }
}
