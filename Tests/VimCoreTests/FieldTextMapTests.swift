import Foundation
import Testing

@testable import VimCore

// Inputs are shapes captured from real Slack drafts, except where a test says otherwise.

@Test func consecutiveLinesGetTheirLineBreaksBack() {
  let map = FieldTextMap(axValue: "one\ntwo\nsix", caretText: "onetwosix")
  #expect(map.text == "one\ntwo\nsix")
}

@Test func offsetsTranslateAcrossALineBreakCaretsSkip() {
  let map = FieldTextMap(axValue: "one\ntwo", caretText: "onetwo")
  #expect(map.caret(forOffset: 5) == 4)
  #expect(map.offset(forCaret: 4) == 5)
  #expect(map.caretRange(forRange: NSRange(location: 4, length: 3)) == NSRange(location: 3, length: 3))
}

@Test func aLineEndAndTheNextLineStartShareACaretAndReadAsTheStart() {
  let map = FieldTextMap(axValue: "one\ntwo", caretText: "onetwo")
  #expect(map.caret(forOffset: 3) == 3)
  #expect(map.caret(forOffset: 4) == 3)
  #expect(map.offset(forCaret: 3) == 4)
}

@Test func anEmojiMidLineIsNotALineBreak() {
  let map = FieldTextMap(axValue: "hello @rob \n\n there", caretText: "hello @rob  there")
  #expect(map.text == "hello @rob  there")
  #expect(map.caret(forOffset: 12) == 12)
}

@Test func aBlankLineIsANewlineInBothSources() {
  let map = FieldTextMap(axValue: "six\nhere", caretText: "six\nhere")
  #expect(map.text == "six\nhere")
  #expect(map.caret(forOffset: 4) == 4)
}

@Test func anEmojiBeforeABlankLineLeavesOneLineBreak() {
  let map = FieldTextMap(axValue: "one\ntwo \n\nsix", caretText: "onetwo \nsix")
  #expect(map.text == "one\ntwo \nsix")
  #expect(map.caret(forOffset: 9) == 8)
}

// Assumed, not captured: an emoji at a line end with no blank line after it.
@Test func axValueAloneCantTellAnEmojiAtALineEndFromOneMidLine() {
  // Measured: "a😀\nb" and "a😀b" read the same from both sources; only the tree differs.
  #expect(FieldTextMap(axValue: "a\n\nb", caretText: "ab").text == "ab")
}

@Test func linesRestoreALineBreakAfterAnEmoji() {
  let map = FieldTextMap(lines: ["a", "b"], caretText: "ab")
  #expect(map?.text == "a\nb")
  #expect(map?.caret(forOffset: 2) == 1)
  #expect(map?.sharesCaretWithNextLine(1) == true)
}

@Test func linesKeepABlankLine() {
  let map = FieldTextMap(lines: ["a", "", "b"], caretText: "a\nb")
  #expect(map?.text == "a\n\nb")
  #expect(map?.caret(forOffset: 1) == 1)
  #expect(map?.caret(forOffset: 2) == 1)
  #expect(map?.caret(forOffset: 3) == 2)
  #expect(map?.caretLength == 3)
}

@Test func aTrailingBlankLineSharesItsCaretWithTheLineEndAbove() {
  let map = FieldTextMap(lines: ["a", ""], caretText: "a\n")
  #expect(map?.text == "a\n")
  #expect(map?.caret(forOffset: 1) == 1)
  #expect(map?.caret(forOffset: 2) == 1)
  #expect(map?.offset(forCaret: 1) == 2)
}

@Test func linesThatDontMatchTheCaretTextAreRejected() {
  #expect(FieldTextMap(lines: ["1. a"], caretText: "a") == nil)
  #expect(FieldTextMap(lines: ["a"], caretText: "ab") == nil)
}

@Test func aSingleBlankLineIsAnEmptyField() {
  let map = FieldTextMap(lines: [""], caretText: "\n")
  #expect(map?.text == "")
  #expect(map?.caret(forOffset: 0) == 0)
}

@Test func anEmptyFieldHasOneCaretPosition() {
  let map = FieldTextMap(axValue: "", caretText: "")
  #expect(map.text == "")
  #expect(map.caret(forOffset: 0) == 0)
  #expect(map.offset(forCaret: 0) == 0)
}

@Test func anEmptiedFieldReportedAsALoneNewlineIsEmpty() {
  #expect(FieldTextMap(axValue: "\n", caretText: "\n").text == "")
  #expect(FieldTextMap(axValue: "\n", caretText: "").text == "")
}

@Test func aLineEndSharesItsCaretWithTheNextLineStart() {
  let map = FieldTextMap(axValue: "one\ntwo", caretText: "onetwo")
  #expect(map.sharesCaretWithNextLine(3))
  #expect(!map.sharesCaretWithNextLine(2))
  #expect(!map.sharesCaretWithNextLine(7))
  #expect(map.lineEnd(sharingCaretWith: 4) == 3)
  #expect(map.lineEnd(sharingCaretWith: 3) == nil)
  #expect(map.lineEnd(sharingCaretWith: 0) == nil)
}

@Test func aBlankLineHasItsOwnCaretSoItSharesNothing() {
  let map = FieldTextMap(axValue: "a\n\nb", caretText: "a\nb")
  #expect(map.text == "a\nb")
  #expect(!map.sharesCaretWithNextLine(1))
}

@Test func aListItemStartsAfterItsMarker() {
  let map = FieldTextMap(lines: ["test:", FieldLine(marker: "•", text: "one"), FieldLine(marker: "•", text: "two")], caretText: "test:•one•two")
  #expect(map?.text == "test:\none\ntwo")
  #expect(map?.caret(forOffset: 6) == 6)
  #expect(map?.offset(forCaret: 6) == 6)
  #expect(map?.caret(forOffset: 9) == 9)
  #expect(map?.offset(forCaret: 9) == 9)
  #expect(map?.offset(forCaret: 10) == 10)
  #expect(map?.lineEnd(sharingCaretWith: 10) == nil)
}

@Test func settingALineEndBeforeAMarkerLandsOnTheNextLine() {
  let map = FieldTextMap(lines: ["test:", FieldLine(marker: "•", text: "one"), FieldLine(marker: "•", text: "two")], caretText: "test:•one•two")
  #expect(map?.caretLandsOnNextLine(5) == true)
  #expect(map?.caretLandsOnNextLine(9) == true)
  #expect(map?.caretLandsOnNextLine(8) == false)
}

@Test func aLineBreakWithItsOwnCaretStaysOnItsLine() {
  #expect(!FieldTextMap(axValue: "one\ntwo", caretText: "one\ntwo").caretLandsOnNextLine(3))
}

@Test func anEmptyListItemSharesItsCaretWithTheLineEndAbove() {
  let map = FieldTextMap(lines: ["t:", FieldLine(marker: "•", text: "")], caretText: "t:•\n")
  #expect(map?.text == "t:\n")
  #expect(map?.offset(forCaret: 2) == 3)
  #expect(map?.caret(forOffset: 3) == 2)
  #expect(map?.lineEnd(sharingCaretWith: 3) == 2)
  #expect(map?.caretLandsOnNextLine(2) == true)
}
