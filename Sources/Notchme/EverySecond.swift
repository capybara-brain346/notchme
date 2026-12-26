import SwiftUI

extension TimelineSchedule where Self == PeriodicTimelineSchedule {
    /// One fixed start for all views, so that they redraw in the same pass. With `.now`, each view adds its own pass.
    static var everySecond: Self { .periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 1) }
}
