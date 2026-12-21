import InkDeskCore
import SwiftUI

struct ExecutorSettingsView: View {
    @ObservedObject var desk: WorkspaceModel
    @Environment(\.dismiss) var dismiss
    @State private var refresh = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L10n.executors).font(.title2.bold())
            Picker(L10n.review, selection: $desk.reader) {
                ForEach(Executor.allCases) { Text($0.rawValue).tag($0) }
            }
            Picker(L10n.research, selection: $desk.researcher) {
                ForEach(Executor.allCases) { Text($0.rawValue).tag($0) }
            }
            Divider()
            ForEach(Executor.allCases) { e in
                HStack {
                    VStack(alignment: .leading) {
                        Text(e.rawValue)
                        Text(e.path ?? L10n.missingBinary(e.name)).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                    Spacer()
                    Button(L10n.locateBinary) {
                        let p = NSOpenPanel()
                        p.allowsMultipleSelection = false
                        p.showsHiddenFiles = true
                        if p.runModal() == .OK, let path = p.url?.path,
                            FileManager.default.isExecutableFile(atPath: path)
                        {
                            UserDefaults.standard.set(path, forKey: "path." + e.name)
                            refresh += 1
                        }
                    }
                }
            }.id(refresh)
            Text(L10n.providerPrivacy).font(.callout).foregroundStyle(.secondary).fixedSize(
                horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L10n.done) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.padding(26).frame(width: 450)
    }
}
