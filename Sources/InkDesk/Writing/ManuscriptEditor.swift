import InkDeskCore
import SwiftUI

struct ManuscriptEditor: NSViewRepresentable {
    @ObservedObject var desk: WorkspaceModel
    let docID: UUID
    final class Coordinator: NSObject, NSTextViewDelegate {
        let desk: WorkspaceModel
        var current: UUID
        init(_ d: WorkspaceModel, _ id: UUID) {
            desk = d
            current = id
        }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView, desk.manuscripts.current.id == current else {
                return
            }
            desk.manuscripts.current.text = view.string
            desk.scheduleSave()
        }
        func textViewDidChangeSelection(_ notification: Notification) {
            guard let view = notification.object as? NSTextView, desk.manuscripts.current.id == current else {
                return
            }
            let range = view.selectedRange()
            let selected = range.length > 0 ? (view.string as NSString).substring(with: range) : ""
            if desk.selected != selected { desk.selected = selected }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(desk, docID) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        let v = scroll.documentView as! NSTextView
        v.isRichText = false
        v.allowsUndo = true
        v.isAutomaticQuoteSubstitutionEnabled = false
        v.isAutomaticTextReplacementEnabled = false
        v.usesFindPanel = true
        v.drawsBackground = false
        scroll.drawsBackground = false
        v.textContainerInset = NSSize(width: 26, height: 15)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 9
        style.paragraphSpacing = 7
        v.defaultParagraphStyle = style
        v.textColor = .textColor
        v.font = NSFont(name: "Songti SC", size: 20) ?? .systemFont(ofSize: 19)
        v.string = desk.manuscripts.current.text
        desk.restorePosition(v)
        v.delegate = context.coordinator
        desk.editor = v
        return scroll
    }
    func updateNSView(_ nsView: NSScrollView, context: Context) {}
}
