/// The widths of the preset row's positions. Each position wants the room its label needs, and
/// has a floor: the room its label needs at the smallest size it may shrink to (never more than
/// it wants). When together they are wider than the row's room, each gives up its room above its
/// floor in proportion to how much it has, until they fit, so a row a little too wide fits
/// without scrolling, its labels shrinking a little. A row that would have to go under the floors
/// cannot fit, so it scrolls, and then every position keeps the room it wants, since shrinking
/// would only make its label smaller or cut it short. `floors` must match `wants` one for one.
public func presetSlots(wants: [Double], floors: [Double], room: Double) -> [Double] {
    guard room.isFinite, floors.count == wants.count else { return wants }
    let total = wants.reduce(0, +)
    guard total > room else { return wants }
    let floors = zip(wants, floors).map { min($0, $1) }
    let spare = zip(wants, floors).map { $0 - $1 }
    let totalSpare = spare.reduce(0, +)
    let over = total - room
    guard totalSpare >= over, totalSpare > 0 else { return wants }
    let keep = 1 - over / totalSpare
    return zip(floors, spare).map { $0 + $1 * keep }
}
