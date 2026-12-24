import SiftCore
import SwiftUI

/// Name the people in a photo (links to a person collection for browsing).
public struct PrismPersonTagRow: View {
    let faceCount: Int
    let initialName: String
    let onCommit: (String) -> Void

    @State private var draftName: String = ""
    @FocusState private var isFocused: Bool

    public init(
        faceCount: Int,
        initialName: String,
        onCommit: @escaping (String) -> Void
    ) {
        self.faceCount = faceCount
        self.initialName = initialName
        self.onCommit = onCommit
        _draftName = State(initialValue: initialName)
    }

    public var body: some View {
        PrismSettingRow(
            title: tr("People", "Personnes"),
            icon: "person.crop.circle",
            description: tr("Give a name to group this photo with others of the same person. Appears under Named people in the sidebar.", "Donnez un nom pour regrouper cette photo avec les autres de la même personne. Il apparaît sous Personnes nommées dans la barre latérale.")
        ) {
            EmptyView()
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "face.smiling")
                        .foregroundStyle(.secondary)
                    Text(faceCount == 1 ? tr("1 face detected", "1 visage détecté") : tr("\(faceCount) faces detected", "\(faceCount) visages détectés"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                TextField(tr("Name this person…", "Nommer cette personne…"), text: $draftName)
                    .textFieldStyle(.roundedBorder)
                    .focused($isFocused)
                    .onSubmit(commit)

                HStack(spacing: 8) {
                    Button(tr("Save name", "Enregistrer le nom")) { commit() }
                        .buttonStyle(.borderedProminent)
                        .prismClickable()
                        .controlSize(.small)
                        .disabled(draftName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    if !initialName.isEmpty {
                        Button(tr("Clear", "Effacer")) {
                            draftName = ""
                            onCommit("")
                        }
                        .buttonStyle(.bordered)
                        .prismClickable()
                        .controlSize(.small)
                    }
                }
            }
        }
        .onChange(of: initialName) { _, newValue in
            if !isFocused {
                draftName = newValue
            }
        }
    }

    private func commit() {
        onCommit(draftName)
        isFocused = false
    }
}
