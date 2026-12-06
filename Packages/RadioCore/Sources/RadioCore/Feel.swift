/// What a control feels like as it moves: a sound with a matching haptic.
public enum Feel: Sendable, Equatable {
    case powerClick, lockClick(callSign: String)
    case tuningStop, volumeStop
    case tuningTick, volumeTick
    case muteIn, muteOut

    public var isTick: Bool { self == .tuningTick || self == .volumeTick }
}

/// The feel of one change of the radio, or nil. At most one, the firmest that applies:
/// power, then a newly locked station click; the wheel moving into or out of the mute step
/// (the first step above OFF) clicks; a wheel newly at the end of its travel stops; passing a
/// tuning ridge ticks; passing a volume step ticks only while on, and never in or out of the
/// mute step. They come with the radio off too (the wheels are mechanical). Pose, suspension
/// and dead stations never feel like anything.
public func feel(from old: Radio, to new: Radio) -> Feel? {
    if new.powerOn != old.powerOn { return .powerClick }
    if let locked = new.tuning.locked?.callSign, locked != old.tuning.locked?.callSign {
        return .lockClick(callSign: locked)
    }
    if !old.muting, new.muting { return .muteIn }
    if old.muting, new.powerOn, !new.muting { return .muteOut }
    if new.position != old.position, new.position == 0 || new.position == 1 {
        return .tuningStop
    }
    if new.wheel != old.wheel, new.wheel == 0 || new.wheel == 1 { return .volumeStop }
    if ticksCrossed(from: old.position, to: new.position, step: Radio.tuningRidge) > 0 { return .tuningTick }
    if old.powerOn, new.powerOn, !old.muting, !new.muting,
       ticksCrossed(from: old.wheel, to: new.wheel, step: Radio.volumeRidge) > 0 {
        return .volumeTick
    }
    return nil
}
