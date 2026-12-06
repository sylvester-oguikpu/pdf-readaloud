// Prints a PDF page's lines with font-size roles, for pdf-readaloud-reader.js.
//   pdf-lines body <pdf>               -> the book's body-text size
//   pdf-lines page <pdf> <index> <body> -> one line per text line: "H\t<text>" (heading) or "T\t<text>"
// Text much smaller than body text (footnotes, footnote markers) is dropped.
import AppKit
import PDFKit

let smallRatio = 0.8
let headingRatio = 1.1

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

func fontSize(_ value: Any?) -> Double? {
    (value as? NSFont).map { Double($0.pointSize) }
}

func bodySize(of pdf: PDFDocument) -> Double {
    var charsBySize: [Double: Int] = [:]
    for index in stride(from: 0, to: pdf.pageCount, by: max(1, pdf.pageCount / 40)) {
        guard let attr = pdf.page(at: index)?.attributedString else { continue }
        attr.enumerateAttribute(.font, in: NSRange(location: 0, length: attr.length)) { value, range, _ in
            if let size = fontSize(value) { charsBySize[(size * 10).rounded() / 10, default: 0] += range.length }
        }
    }
    guard let mostCommon = charsBySize.max(by: { $0.value < $1.value }) else { fail("No text found in PDF") }
    return mostCommon.key
}

func printPage(_ pdf: PDFDocument, index: Int, body: Double) {
    guard let attr = pdf.page(at: index)?.attributedString else { return }
    let text = attr.string as NSString
    var lineStart = 0
    while lineStart < text.length {
        let lineRange = text.lineRange(for: NSRange(location: lineStart, length: 0))
        lineStart = NSMaxRange(lineRange)
        var kept = ""
        var largestSize = 0.0
        attr.enumerateAttribute(.font, in: lineRange) { value, range, _ in
            let size = fontSize(value) ?? body
            if size < body * smallRatio { return }
            kept += text.substring(with: range)
            if !text.substring(with: range).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                largestSize = max(largestSize, size)
            }
        }
        let line = kept.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.isEmpty { continue }
        print((largestSize > body * headingRatio ? "H\t" : "T\t") + line)
    }
}

let args = CommandLine.arguments
guard args.count >= 3, let pdf = PDFDocument(url: URL(fileURLWithPath: args[2])) else {
    fail("usage: pdf-lines body <pdf> | pdf-lines page <pdf> <index> <body>")
}
switch args[1] {
case "body":
    print(bodySize(of: pdf))
case "page":
    guard args.count == 5, let index = Int(args[3]), let body = Double(args[4]) else {
        fail("usage: pdf-lines page <pdf> <index> <body>")
    }
    printPage(pdf, index: index, body: body)
default:
    fail("unknown command: \(args[1])")
}
