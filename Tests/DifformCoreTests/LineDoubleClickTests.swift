import Testing
@testable import DifformCore

/// A double click on a line edits it, an unchanged line in read-only mode included (card Uguale).
/// Author: Rocco Casadei, a.k.a. Roccobot
@Suite("Line double click")
struct LineDoubleClickTests {
    @Test func anyLineIsEditedAlsoReadOnly() {
        // The read-only click on the text of an unchanged line: nothing open, any spot of the row.
        for fraction in [0.02, 0.3, 0.49] {
            #expect(LineDoubleClick.side(row: 4, sideBySide: true, fraction: fraction, leftIsEmpty: false,
                                         openEditor: nil, freeEditing: false) == .left)
        }
        #expect(LineDoubleClick.side(row: 4, sideBySide: false, fraction: 0.6, leftIsEmpty: false,
                                     openEditor: nil, freeEditing: false) == .left)
    }

    @Test func theHalfChoosesTheSide() {
        #expect(LineDoubleClick.side(row: 0, sideBySide: true, fraction: 0.5, leftIsEmpty: false,
                                     openEditor: nil, freeEditing: false) == .right)
        #expect(LineDoubleClick.side(row: 0, sideBySide: true, fraction: 0.9, leftIsEmpty: true,
                                     openEditor: nil, freeEditing: false) == .right)
    }

    @Test func oneColumnEditsBWhereAHasNoLines() {
        #expect(LineDoubleClick.side(row: 2, sideBySide: false, fraction: 0.1, leftIsEmpty: true,
                                     openEditor: nil, freeEditing: false) == .right)
    }

    @Test func oneColumnEditsTheLinesUnderThePointer() {
        #expect(LineDoubleClick.side(row: 2, sideBySide: false, fraction: 0.1, leftIsEmpty: false, pointed: .right,
                                     openEditor: nil, freeEditing: false) == .right)
        // The editor takes the place of the lines of its side, with no lines under the pointer.
        #expect(LineDoubleClick.side(row: 2, sideBySide: false, fraction: 0.1, leftIsEmpty: false, pointed: nil,
                                     openEditor: (2, .right), freeEditing: false) == nil)
        #expect(LineDoubleClick.side(row: 2, sideBySide: false, fraction: 0.1, leftIsEmpty: false, pointed: .left,
                                     openEditor: (2, .right), freeEditing: false) == .left)
    }

    @Test func insideTheOpenEditorTheClickSelectsAWord() {
        #expect(LineDoubleClick.side(row: 3, sideBySide: true, fraction: 0.2, leftIsEmpty: false,
                                     openEditor: (3, .left), freeEditing: false) == nil)
        // The other half of the same row, or another row, opens there.
        #expect(LineDoubleClick.side(row: 3, sideBySide: true, fraction: 0.8, leftIsEmpty: false,
                                     openEditor: (3, .left), freeEditing: false) == .right)
        #expect(LineDoubleClick.side(row: 5, sideBySide: true, fraction: 0.2, leftIsEmpty: false,
                                     openEditor: (3, .left), freeEditing: false) == .left)
    }

    @Test func freeEditingTakesEveryClick() {
        #expect(LineDoubleClick.side(row: 1, sideBySide: true, fraction: 0.2, leftIsEmpty: false,
                                     openEditor: nil, freeEditing: true) == nil)
    }
}
