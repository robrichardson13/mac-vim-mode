/// One element of a field's Accessibility tree.
public struct FieldNode: Sendable {
  public let role: String
  public let subrole: String
  public let value: String
  public let children: [FieldNode]

  public init(role: String, subrole: String = "", value: String = "", children: [FieldNode] = []) {
    self.role = role
    self.subrole = subrole
    self.value = value
    self.children = children
  }
}

/// One line of a field. A list item's marker takes caret positions but can't be edited, and Slack
/// won't put the caret before it, so it stays out of the text.
public struct FieldLine: Equatable, Sendable {
  public let marker: String
  public let text: String

  public init(marker: String = "", text: String) {
    self.marker = marker
    self.text = text
  }
}

/// The field's real lines, emoji left out because they have no caret position. Nil when the tree
/// has no structure to read, as in a plain native text view.
public func fieldLines(in root: FieldNode) -> [FieldLine]? {
  guard !root.children.isEmpty else { return nil }
  var collector = LineCollector()
  for child in root.children { collector.add(child) }
  collector.finishLine()
  return collector.lines
}

private struct LineCollector {
  var lines: [FieldLine] = []
  private var currentLine: String?

  mutating func add(_ node: FieldNode) {
    switch node.role {
    case "AXStaticText":
      currentLine = (currentLine ?? "") + node.value
    case "AXImage":
      currentLine = currentLine ?? ""
    case "AXGroup" where node.subrole.hasSuffix("StyleGroup"):
      for child in node.children { add(child) }
    case "AXList" where !node.children.isEmpty:
      finishLine()
      for item in node.children { addListItem(item) }
    case "AXGroup", "AXList":
      finishLine()
      if node.children.isEmpty { lines.append(FieldLine(text: "")) }
      for child in node.children { add(child) }
      finishLine()
    default:
      for child in node.children { add(child) }
    }
  }

  /// Slack exposes an item's marker as a group of its own ahead of the item's text, and an empty
  /// item as that group alone.
  private mutating func addListItem(_ item: FieldNode) {
    var collector = LineCollector()
    collector.add(item)
    collector.finishLine()
    let itemLines = collector.lines
    if itemLines.count == 1, item.children.count == 1, item.children[0].role == "AXGroup" {
      lines.append(FieldLine(marker: itemLines[0].text, text: ""))
      return
    }
    guard itemLines.count > 1, itemLines[0].marker.isEmpty, itemLines[1].marker.isEmpty else {
      lines += itemLines
      return
    }
    lines.append(FieldLine(marker: itemLines[0].text, text: itemLines[1].text))
    lines += itemLines.dropFirst(2)
  }

  mutating func finishLine() {
    if let currentLine { lines.append(FieldLine(text: currentLine)) }
    currentLine = nil
  }
}
