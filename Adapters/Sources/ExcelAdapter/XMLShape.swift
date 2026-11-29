import Foundation

/// The shape of a part before CoreXLSX parses it (PR #81 round 1). XMLCoder builds the whole tree
/// recursively, and merges each element's children by copying, so a deep part overflows the
/// stack and a wide one takes time in the square of its children. One streaming pass of the
/// parser XMLCoder itself uses, on a part already refused a DTD, counts both and stops at the
/// first limit passed.
enum XMLShape {
  /// Within `maxXMLDepth`, `maxXMLElements` and `maxXMLChildren`. A part that is not well-formed
  /// fits when the parser stops on it within the limits: CoreXLSX then reports it.
  static func fits(_ data: Data, limits: WorkbookLimits) -> Bool {
    let parser = XMLParser(data: data)
    parser.shouldResolveExternalEntities = false
    let counter = Counter(limits: limits)
    parser.delegate = counter
    parser.parse()
    return !counter.exceeded
  }

  private final class Counter: NSObject, XMLParserDelegate {
    let limits: WorkbookLimits
    var elements = 0
    /// The children seen so far of each open element, the document first.
    var children = [0]
    var exceeded = false

    init(limits: WorkbookLimits) {
      self.limits = limits
    }

    func parser(
      _ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]
    ) {
      elements += 1
      children[children.count - 1] += 1
      // `children` holds the document and each open element, so its count is the depth plus one.
      guard elements <= limits.maxXMLElements, children.count <= limits.maxXMLDepth,
        children[children.count - 1] <= limits.maxXMLChildren
      else {
        exceeded = true
        parser.abortParsing()
        return
      }
      children.append(0)
    }

    func parser(
      _ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
      qualifiedName qName: String?
    ) {
      if children.count > 1 { children.removeLast() }
    }
  }
}
