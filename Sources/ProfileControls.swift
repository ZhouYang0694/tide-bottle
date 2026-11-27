import SwiftUI

private enum ProfileEdit: Int, Identifiable {
    case create, rename
    var id: Self { self }
}

private final class ProfileDraft: ObservableObject {
    @Published var edit: ProfileEdit?
    @Published var deleting: WorkProfile?
    @Published var name = ""
    @Published var copyCurrent = true
    private(set) var original: WorkProfile?

    func begin(_ edit: ProfileEdit, current: WorkProfile) {
        original = current
        name = edit == .rename ? current.displayName : ""
        copyCurrent = true
        self.edit = edit
    }
}

struct ProfileControls: View {
    @ObservedObject var monitor: TideMonitor
    @Environment(\.colorScheme) private var scheme
    @StateObject private var draft = ProfileDraft()

    var body: some View {
        HStack(spacing:10) {
            Picker(localized("Current profile"),selection:Binding(get:{monitor.archive.activeProfileID},set:monitor.selectProfile)) {
                ForEach(monitor.archive.profiles) { profile in Text(profile.displayName).tag(profile.id) }
            }.pickerStyle(.menu).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
            Button { draft.begin(.create,current:monitor.archive.activeProfile) } label: {
                Label(localized("New profile…"),systemImage:"plus").foregroundStyle(scheme == .dark ? Color(white:0.94) : Color(white:0.13))
            }.glassControl()
            Menu {
                Button(localized("Rename…")) { draft.begin(.rename,current:monitor.archive.activeProfile) }
                Button(localized("Delete profile…"),role:.destructive) { draft.deleting = monitor.archive.activeProfile }
                    .disabled(monitor.archive.profiles.count < 2)
            } label: { Image(systemName:"ellipsis.circle") }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                .accessibilityLabel(localized("More profile actions")).help(localized("Rename or delete this profile"))
        }
        .sheet(item:$draft.edit) { operation in
            if let original = draft.original { ProfileEditor(monitor:monitor,draft:draft,operation:operation,original:original) }
        }
        .alert(item:$draft.deleting) { profile in
            Alert(title:Text(localized("Delete “%@”?", profile.displayName)),message:Text(localized("This will remove the profile and its rules.")),
                  primaryButton:.destructive(Text(localized("Delete"))) { monitor.deleteProfile(profile.id) },secondaryButton:.cancel(Text(localized("Cancel"))))
        }
        .onChange(of:monitor.modeRevision) { _ in draft.edit = nil; draft.deleting = nil }
    }
}

private struct ProfileEditor: View {
    @ObservedObject var monitor: TideMonitor
    @ObservedObject var draft: ProfileDraft
    let operation: ProfileEdit
    let original: WorkProfile
    @Environment(\.dismiss) private var dismiss
    @FocusState private var naming: Bool

    private var valid: Bool { monitor.archive.canNameProfile(draft.name,except:operation == .rename ? original.id : nil) }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            Text(operation == .create ? localized("New work profile") : localized("Rename work profile")).font(.title2.bold())
            VStack(alignment:.leading,spacing:6) {
                Text(localized("Profile name"))
                TextField(localized("For example, writing a paper"),text:$draft.name).textFieldStyle(.roundedBorder).focused($naming)
                if !draft.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !valid {
                    Text(localized("This name is already in use.")).font(.callout).foregroundStyle(.secondary)
                }
            }
            if operation == .create {
                Toggle(localized("Copy rules from “%@”", original.displayName),isOn:$draft.copyCurrent)
                Text(draft.copyCurrent ? localized("Copy both lists and the fallback action. You can edit each profile separately.") : localized("Start with empty lists. Unlisted windows keep the tide steady."))
                    .font(.callout).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button(localized("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(operation == .create ? localized("Create and switch") : localized("Save")) {
                    guard monitor.archive.activeProfileID == original.id, !monitor.archive.isLeisure else { dismiss(); return }
                    let saved = operation == .create ? monitor.addProfile(draft.name,copyCurrent:draft.copyCurrent) : monitor.renameProfile(original.id,to:draft.name)
                    if saved { dismiss() }
                }.keyboardShortcut(.defaultAction).disabled(!valid)
            }
        }.padding(24).frame(width:370).onAppear { naming = true }
    }
}
