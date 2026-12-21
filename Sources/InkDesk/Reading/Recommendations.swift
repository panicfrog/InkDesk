import InkDeskCore
import SwiftUI

struct Recommendations: View {
    let books: [Reading]
    @Binding var open: Reading?
    @State private var offset = 0
    @State private var all = false
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(all ? L10n.browse : L10n.forNow).font(.headline)
                Spacer()
                if !all && books.count > 3 {
                    Button(L10n.refresh) { offset = (offset + 3) % books.count }.buttonStyle(.link)
                }
            }
            ForEach(0..<(all ? books.count : min(3, books.count)), id: \.self) { i in
                let b = books[(i + (all ? 0 : offset)) % books.count]
                Button {
                    open = b
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(b.link.isEmpty ? L10n.offlineOnline : L10n.offlineOriginal).font(.caption)
                            .foregroundStyle(.secondary)
                        HStack {
                            Text(b.title).font(.system(size: 17, weight: .semibold, design: .serif))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        Text(b.detail).font(.callout).lineSpacing(3).foregroundStyle(.secondary).fixedSize(
                            horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(15).background(
                        .background, in: RoundedRectangle(cornerRadius: 12)
                    ).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Button(all ? L10n.collapse : L10n.expand) { all.toggle() }.buttonStyle(.link)
            Text(L10n.readingPrivacy).font(.caption).foregroundStyle(.secondary)
        }
    }
}
