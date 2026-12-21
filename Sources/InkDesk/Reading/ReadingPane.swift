import InkDeskCore
import SwiftUI

struct ReadingPane: View {
    let book: Reading
    let close: () -> Void
    @State var error = false
    @State var busy = true
    @AppStorage("reading.size") var size: Double = 18
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(L10n.returnToWriting, systemImage: "chevron.left", action: close).keyboardShortcut(
                    .escape, modifiers: [])
                Spacer()
                Button(L10n.small) { size = max(14, size - 2) }
                Button(L10n.large) { size = min(28, size + 2) }
                if let url = URL(string: book.link), url.scheme == "https" {
                    Link(destination: url) { Image(systemName: "safari") }.help(L10n.openBrowser)
                }
            }.buttonStyle(.borderless).padding()
            Divider()
            if book.link.isEmpty {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(book.title).font(.system(size: size + 10, weight: .medium, design: .serif))
                        Text(L10n.shortStory).font(.caption).foregroundStyle(.secondary)
                        Text(book.prose).font(.custom("Songti SC", size: size)).lineSpacing(10).textSelection(
                            .enabled)
                        Button(L10n.keepWriting, action: close).buttonStyle(.link)
                    }.padding(26)
                }
            } else if error {
                VStack(spacing: 18) {
                    Text(L10n.noNetwork)
                    Button(L10n.retry) {
                        busy = true
                        error = false
                    }
                }.padding(25).frame(maxHeight: .infinity)
            } else {
                HStack {
                    Text(book.title).font(.headline)
                    Spacer()
                    if busy { ProgressView().controlSize(.small) }
                }.padding(12)
                OnlinePageView(title: book, error: $error, busy: $busy, size: size)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .textBackgroundColor))
    }
}
