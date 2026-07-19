import SwiftUI
import SwiftData

/// Chọn các bộ dựng sẵn (curated theo kích thước + theo chủ đề TOEIC) để thêm.
struct AddBuiltInSetView: View {
    /// Context của view cha (mainContext mà @Query đang quan sát). Trên macOS, sheet ở
    /// cửa sổ riêng không kế thừa context từ .modelContainer, nên phải truyền vào.
    let modelContext: ModelContext
    let userID: String
    @Environment(\.dismiss) private var dismiss

    @State private var addedIDs: Set<String> = []

    var body: some View {
        List {
            Section("Bộ tổng hợp") {
                ForEach(StudySetCatalog.curatedTemplates) { template in
                    templateRow(template)
                }
            }
            Section("Theo chủ đề TOEIC") {
                ForEach(StudySetCatalog.categoryTemplates) { template in
                    templateRow(template)
                }
            }
        }
        .navigationTitle("Bộ dựng sẵn")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #else
        // macOS: sheet co theo nội dung, cần frame tối thiểu để List không sụp chiều cao về 0.
        .frame(minWidth: 420, minHeight: 520)
        #endif
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Xong") { dismiss() }.bold()
            }
        }
    }

    private func templateRow(_ template: StudySetTemplate) -> some View {
        let isAdded = addedIDs.contains(template.id)
        return Button {
            StudySetCatalog.createSet(from: template, ownerUserID: userID, in: modelContext)
            addedIDs.insert(template.id)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: template.iconName)
                    .foregroundStyle(.tint)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(template.name).foregroundStyle(.primary)
                    Text(template.detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: isAdded ? "checkmark.circle.fill" : "plus.circle")
                    .foregroundStyle(isAdded ? .green : .accentColor)
            }
        }
        .buttonStyle(.plain)
        .disabled(isAdded)
    }
}
