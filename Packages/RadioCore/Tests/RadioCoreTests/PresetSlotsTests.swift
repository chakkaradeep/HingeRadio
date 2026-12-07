import Testing
@testable import RadioCore

@Test func slotsThatFitKeepTheirWidths() {
    #expect(presetSlots(wants: [65, 117], floors: [65, 90], room: 200) == [65, 117])
}

/// Two stations a little too wide for an iPhone's row: the wider one gives up its room above
/// its floor, so the row fits and does not scroll.
@Test func slotsALittleTooWideGiveUpRoomAboveTheirFloors() {
    let slots = presetSlots(wants: [117, 65], floors: [90, 65], room: 172)
    #expect(abs(slots.reduce(0, +) - 172) < 1e-9)
    #expect(abs(slots[0] - 107) < 1e-9)
    #expect(slots[1] == 65)
}

@Test func eachSlotGivesUpInProportionToItsSpareRoom() {
    // Spare room 40 and 20, 30 too much: each gives up half of its spare.
    let slots = presetSlots(wants: [105, 85, 65], floors: [65, 65, 65], room: 225)
    #expect(abs(slots[0] - 85) < 1e-9)
    #expect(abs(slots[1] - 75) < 1e-9)
    #expect(slots[2] == 65)
}

/// A row that would have to go under its floors to fit (each label's room at the smallest size
/// it may shrink to) does not shrink at all: it scrolls, and every label keeps its room.
@Test func aRowThatCannotFitKeepsItsWidthsAndScrolls() {
    #expect(presetSlots(wants: [117, 65, 117, 90], floors: [90, 65, 90, 70], room: 300)
            == [117, 65, 117, 90])
}

/// A floor above what a slot wants is the want.
@Test func aFloorNeverWidensASlot() {
    let slots = presetSlots(wants: [117, 50], floors: [90, 65], room: 150)
    #expect(slots[1] == 50)
    #expect(abs(slots[0] - 100) < 1e-9)
}

@Test func oddRoomsAreSafe() {
    #expect(presetSlots(wants: [], floors: [], room: 172) == [])
    #expect(presetSlots(wants: [117, 65], floors: [90, 65], room: 0) == [117, 65])
    #expect(presetSlots(wants: [117, 65], floors: [90, 65], room: .nan) == [117, 65])
    #expect(presetSlots(wants: [117, 65], floors: [90], room: 150) == [117, 65])
}
