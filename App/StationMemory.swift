import Foundation
import RadioCore

/// Where the radio was left, the locked station's call sign and the needle position, kept in the
/// app's defaults so it opens there next time (see `Radio.init(stations:config:poseConfig:station:position:)`,
/// which decides what a saved value is worth). Written only when the needle settles, never per frame.
struct StationMemory {
    static let stationKey = "HingeRadioStation"
    static let positionKey = "HingeRadioPosition"
    /// What the old tappable MUTING lamp kept. Muting is now the volume wheel's first step.
    static let oldMutingSetting = "HingeRadioMuting"
    /// Where the bands' radio kept its band. The bands are gone.
    static let oldBandSetting = "HingeRadioBand"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// The saved call sign, or nil when none was saved (the needle was left in static) or it is
    /// not text.
    var station: String? { defaults.object(forKey: Self.stationKey) as? String }

    /// The saved position, or nil when none was saved or it is not a number.
    var position: Double? { (defaults.object(forKey: Self.positionKey) as? NSNumber)?.doubleValue }

    func keep(_ remembered: Remembered) {
        if let station = remembered.station {
            defaults.set(station, forKey: Self.stationKey)
        } else {
            defaults.removeObject(forKey: Self.stationKey)
        }
        defaults.set(remembered.position, forKey: Self.positionKey)
    }

    /// Drops the setting the old tappable MUTING lamp kept; called at launch.
    func forgetOldMuting() { defaults.removeObject(forKey: Self.oldMutingSetting) }

    /// Drops the band the old radio kept; called at launch.
    func forgetOldBand() { defaults.removeObject(forKey: Self.oldBandSetting) }
}
