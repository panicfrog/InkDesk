import InkDeskCore
import SwiftUI

struct AnnotationView: View {
    let note: Note
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Image(systemName: note.search ? "magnifyingglass" : "pencil.line")
                Text(note.provider ?? "AI")
                Spacer()
                Text(note.date.formatted(date: .abbreviated, time: .shortened))
            }.font(.caption).foregroundStyle(.secondary)
            Text(note.question).font(.headline).textSelection(.enabled)
            ForEach(Array(note.response.components(separatedBy: "\n").enumerated()), id: \.offset) {
                _, line in
                if !line.isEmpty {
                    if let url = URL(string: line.trimmingCharacters(in: .whitespaces)),
                        url.scheme == "https", let host = url.host
                    {
                        Link("↗ " + host, destination: url).help(url.absoluteString)
                    } else {
                        Text(
                            (try? AttributedString(
                                markdown: line,
                                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                                ?? AttributedString(line)
                        ).lineSpacing(4).textSelection(.enabled)
                    }
                }
            }
            if !note.excerpt.isEmpty {
                DisclosureGroup(L10n.showExcerpt) {
                    Text(note.excerpt).foregroundStyle(.secondary).textSelection(.enabled)
                }.font(.callout)
            }
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(
            .background, in: RoundedRectangle(cornerRadius: 12)
        )
        .environment(
            \.openURL,
            OpenURLAction { $0.scheme == "https" || $0.scheme == "http" ? .systemAction : .discarded })
    }
}
