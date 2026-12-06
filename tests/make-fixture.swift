// Writes a 2-page test PDF: 10.5 pt body text, a 14 pt heading and a 7 pt footnote on each page.
import AppKit

let url = URL(fileURLWithPath: CommandLine.arguments[1])
var box = CGRect(x: 0, y: 0, width: 612, height: 792)
guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else {
    FileHandle.standardError.write(Data("cannot create \(url.path)\n".utf8))
    exit(1)
}

func draw(_ text: String, size: CGFloat, at y: CGFloat) {
    let line = NSAttributedString(string: text, attributes: [.font: NSFont(name: "Helvetica", size: size)!])
    context.textPosition = CGPoint(x: 72, y: y)
    CTLineDraw(CTLineCreateWithAttributedString(line), context)
}

for page in 1...2 {
    context.beginPDFPage(nil)
    draw("Heading Number \(page)", size: 14, at: 700)
    for (offset, text) in [
        "Body text says the data pipeline runs every hour,", "and the scheduler retries failed tasks twice.",
        "Engineers review the results each morning.", "Most failures come from upstream changes.",
    ].enumerated() {
        draw(text, size: 10.5, at: 660 - CGFloat(offset) * 16)
    }
    draw("1 Footnote text that should be dropped.", size: 7, at: 100)
    context.endPDFPage()
}
context.closePDF()
