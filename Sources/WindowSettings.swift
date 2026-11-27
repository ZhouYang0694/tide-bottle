import SwiftUI
import UniformTypeIdentifiers

struct WindowSettings: View {
    @ObservedObject var monitor: TideMonitor
    @ObservedObject var form: RuleForm

    var body: some View {
        Form {
            Section {
                ProfileControls(monitor:monitor)
            } footer: { Text(localized("Each profile has its own allowlist, blocklist and fallback action.")) }
            Section {
                HStack {
                    Button(localized("Add manually…")) { form.begin(.manual,monitor:monitor) }
                    Button(localized("Add from window…")) { form.recognize(monitor.captureSource(),monitor:monitor) }
                    Spacer()
                    Button(localized("Test rules…")) { form.test(monitor) }
                }
                Picker(localized("Unlisted apps and windows"),selection:Binding(get:{monitor.archive.otherTide},set:monitor.setOtherTide)) {
                    ForEach(OtherTide.allCases,id:\.self) { Text($0.name).tag($0) }
                }.pickerStyle(.segmented)
            }
            Section {
                HStack(alignment:.top,spacing:14) {
                    group(.allowlist)
                    Divider()
                    group(.blocklist)
                }.padding(.vertical,6)
            }
            if monitor.archive.windowRules.contains(where:{ $0.action == .hold }) {
                Section { group(.hold) }
            }
            Section {
                Toggle(localized("Read window titles and websites"),isOn:Binding(get:{monitor.windowRecognition},set:monitor.setWindowRecognition))
                if monitor.windowRecognition && !monitor.windowPermission {
                    HStack {
                        Text(localized("Waiting for Accessibility permission")).foregroundStyle(.secondary)
                        Spacer()
                        Button(localized("Open System Settings…"),action:monitor.openWindowPermissionSettings)
                    }
                }
                if let last = monitor.session.lastExternal {
                    Text(last.app.displayName + " · " + monitor.session.decision(for:last).label)
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2)
                }
            } footer: { Text(localized("Whole-app rules take priority, followed by individual windows, title keywords and domains.")) }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
        .sheet(item:$form.sheet) { mode in
            WindowRuleSheet(monitor:monitor,form:form,mode:mode)
        }
    }

    private func group(_ action: WindowAction) -> some View {
        let rules = monitor.archive.windowRules.filter { $0.action == action }
        let icon = action == .allowlist ? "arrow.down.circle.fill" : (action == .blocklist ? "arrow.up.circle.fill" : "pause.circle.fill")
        return VStack(alignment:.leading,spacing:8) {
            Label {
                Text(action.label).font(.headline)
            } icon: {
                Image(systemName:icon).foregroundStyle(action == .blocklist ? Color.orange : Color.teal)
            }
            if rules.isEmpty { Text(localized("No rules yet")).font(.callout).foregroundStyle(.secondary) }
            ForEach(rules) { rule in
                HStack(spacing:5) {
                    Button { form.begin(.edit,rule:rule,monitor:monitor) } label: {
                        Text(rule.label).lineLimit(2).multilineTextAlignment(.leading)
                            .frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                    }.buttonStyle(.plain).help(localized("Edit %@", rule.label))
                    Button { monitor.removeWindowRule(rule.id) } label: { Image(systemName:"minus.circle") }
                        .buttonStyle(.borderless).accessibilityLabel(localized("Remove %@", rule.label))
                }
            }
        }.frame(maxWidth:.infinity,alignment:.topLeading)
    }
}

private struct WindowRuleSheet: View {
    @ObservedObject var monitor: TideMonitor
    @ObservedObject var form: RuleForm
    let mode: RuleSheet

    private var selectedApp: TideApp? { form.options.first { $0.id == form.appID } }

    var body: some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Text(title).font(.title2.weight(.semibold))
                Spacer()
                Text(monitor.archive.activeProfile.displayName).font(.callout).foregroundStyle(.secondary).lineLimit(1)
            }
            if mode == .test { tester(form.options) }
            else {
                if mode == .recognized { captureInfo }
                editor.disabled(form.reading)
            }
            if let message = form.message { Text(message).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true) }
            Divider()
            HStack {
                Spacer()
                if mode == .test {
                    Button(localized("Done")) { form.sheet = nil }.keyboardShortcut(.defaultAction)
                } else {
                    Button(localized("Cancel")) { form.sheet = nil }.keyboardShortcut(.cancelAction)
                    Button(mode == .edit ? localized("Save changes") : localized("Add to %@", form.action.name)) {
                        if let draft = form.rule() { form.commit(draft,monitor:monitor) }
                    }.keyboardShortcut(.defaultAction).disabled(form.reading || form.rule() == nil)
                }
            }
        }.padding(22).frame(minWidth:490,idealWidth:520)
        .task(id:windowQuery) {
            if mode != .recognized { await form.loadWindows(monitor) }
        }
        .onChange(of:monitor.windowPermission) { ready in
            if ready && mode == .recognized && form.captured?.window?.title.isEmpty != false {
                form.refreshCapture(monitor)
            }
        }
        .alert(item:$form.pending) { move in
            let old = move.previous[0]
            let targets = move.previous.map(\.label).joined(separator:localized(", "))
            return Alert(title:Text(localized("Move to %@?", move.rule.action.name)),
                         message:Text(localized("%1$@ is already in %2$@. Moving it removes the old rule and applies %3$@.", targets, old.action.name, move.rule.action.label)),
                         primaryButton:.default(Text(localized("Move to %@", move.rule.action.name))) {
                            form.pending = nil
                            form.commit(move.rule,monitor:monitor,confirmed:move.previous)
                         },secondaryButton:.cancel(Text(localized("Cancel"))) { form.pending = nil })
        }
        .fileImporter(isPresented:$form.choosingApp,allowedContentTypes:[.applicationBundle]) { result in
            switch result {
            case .success(let url): form.selectBundle(url)
            case .failure(let error): if (error as NSError).code != NSUserCancelledError { form.message = error.localizedDescription }
            }
        }
    }

    private var title: String {
        switch mode {
        case .manual: return localized("Add manually")
        case .recognized: return localized("Add from window")
        case .edit: return localized("Edit rule")
        case .test: return localized("Test rules")
        }
    }

    private var windowQuery: String {
        [form.ruleID.uuidString,form.appID,form.field.rawValue,String(monitor.windowPermission),String(monitor.windowRecognition)].joined(separator:"|")
    }

    @ViewBuilder private var captureInfo: some View {
        if let target = form.captured {
            VStack(alignment:.leading,spacing:3) {
                Text(target.app.displayName).fontWeight(.medium)
                if form.reading { Text(localized("Reading the previous window…")).foregroundStyle(.secondary) }
                else if let window = target.window {
                    Text(window.title.isEmpty ? (window.key.map { localized("Window #%@", String($0.number)) } ?? localized("Window title unavailable")) : window.title)
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2)
                    if window.title.isEmpty && monitor.windowPermission {
                        Button(localized("Read window again"),action:{ form.refreshCapture(monitor) }).controlSize(.small)
                    }
                } else {
                    Text(localized("App detected. Select the whole app or turn on window reading.")).font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var editor: some View {
        VStack(alignment:.leading,spacing:12) {
            Picker(localized("Match"),selection:$form.field) {
                Text(localized("Whole app")).tag(WindowRuleField.application)
                Text(localized("This window")).tag(WindowRuleField.window)
                Text(localized("Title contains")).tag(WindowRuleField.title)
                if mode != .recognized || form.captured?.window?.domain != nil { Text(localized("Website domain")).tag(WindowRuleField.domain) }
            }.pickerStyle(.segmented)
            if form.field != .domain && mode != .recognized {
                HStack {
                    Picker(localized("App"),selection:$form.appID) {
                        Text(form.field == .title ? localized("All apps") : localized("Choose an app")).tag("")
                        ForEach(form.options) { Text($0.displayName).tag($0.id) }
                    }
                    Button(localized("Browse…")) { form.choosingApp = true }
                }
            }
            scopeDetails
            if form.field != .application && !monitor.windowPermission {
                HStack {
                    Text(localized("Enable window reading and allow Accessibility access to identify background windows and their titles.")).font(.callout).foregroundStyle(.secondary)
                    Spacer()
                    if monitor.windowRecognition {
                        Button(localized("Open System Settings…"),action:monitor.openWindowPermissionSettings)
                    } else {
                        Button(localized("Enable window reading")) { monitor.setWindowRecognition(true) }
                    }
                }
            }
            Picker(localized("List"),selection:$form.action) {
                Text(WindowAction.allowlist.label).tag(WindowAction.allowlist)
                Text(WindowAction.blocklist.label).tag(WindowAction.blocklist)
                if form.action == .hold { Text(localized("Always hold")).tag(WindowAction.hold) }
            }.pickerStyle(.segmented)
            if let app = selectedApp, form.field != .application && form.field != .domain,
               let whole = monitor.archive.wholeAppRule(for:app) {
                Text(localized("The whole-app rule for %1$@ (%2$@) takes priority. Remove it to match this rule.", app.displayName, whole.action.label))
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let draft = form.rule(),
               let same = monitor.archive.windowRules.first(where:{ $0.sameCondition(as:draft) && $0.action == draft.action }) {
                Text(localized("This target is already in %@.", same.action.name)).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var scopeDetails: some View {
        switch form.field {
        case .application:
            Text(localized("All windows in this app use the same tide action.")).font(.callout).foregroundStyle(.secondary)
        case .window:
            if mode == .recognized {
                if form.captured?.window?.key == nil { Text(localized("No window is available to select right now.")).font(.callout).foregroundStyle(.secondary) }
            } else if selectedApp != nil {
                Picker(localized("Open windows"),selection:$form.selectedKey) {
                    Text(form.lookingUpWindows ? localized("Reading…") : localized("Choose a window")).tag(nil as WindowKey?)
                    ForEach(form.windows) { Text($0.name).tag(Optional($0.key)) }
                }
                if !form.lookingUpWindows && form.windows.isEmpty { Text(localized("This app has no available windows.")).font(.callout).foregroundStyle(.secondary) }
            }
            Text(localized("A title change keeps this window’s rule active. Closing the window expires the rule.")).font(.callout).foregroundStyle(.secondary)
        case .title:
            TextField(localized("Title keyword"),text:$form.keyword).textFieldStyle(.roundedBorder)
            Text(mode == .recognized ? localized("Shorten the detected title to match future windows in this app that contain the keyword.") :
                  (selectedApp == nil ? localized("Match window titles across all apps.") : localized("Leave the keyword empty to save a whole-app rule.")))
                .font(.callout).foregroundStyle(.secondary)
        case .domain:
            TextField(localized("Website domain, e.g. chatgpt.com"),text:$form.website).textFieldStyle(.roundedBorder)
            Text(localized("Matches this domain and its subdomains in Safari and Google Chrome.")).font(.callout).foregroundStyle(.secondary)
        }
        if (form.field == .title || form.field == .domain) && (!monitor.windowRecognition || !monitor.windowPermission) {
            HStack {
                Text(localized("Matching titles and websites requires Accessibility access.")).font(.callout)
                Button(monitor.windowRecognition ? localized("Open System Settings…") : localized("Enable title and website detection")) {
                    if monitor.windowRecognition { monitor.openWindowPermissionSettings() }
                    else { monitor.setWindowRecognition(true) }
                }
            }
        }
    }

    @ViewBuilder private func tester(_ apps:[TideApp]) -> some View {
        HStack {
            Button(localized("Video page")) { form.useSample(tutorial:false) }
            Button(localized("Tutorial on the same site")) { form.useSample(tutorial:true) }
        }.controlSize(.small)
        Picker(localized("Sample app"),selection:$form.appID) {
            ForEach(apps) { app in Text(app.displayName).tag(app.id) }
        }
        TextField(localized("Window title (optional)"),text:$form.sampleTitle).textFieldStyle(.roundedBorder)
        if WindowReader.browsers.contains(form.appID) {
            TextField(localized("Website domain"),text:$form.sampleDomain).textFieldStyle(.roundedBorder)
        }
        let app = apps.first { $0.id == form.appID } ?? TideApp(id:form.appID,name:form.appID)
        let domain = WindowReader.browsers.contains(app.id) ? WebDomain.pattern(form.sampleDomain) : nil
        let focus = TideFocus(app:app,window:WindowDetails(title:form.sampleTitle,domain:domain))
        Label(TideDecision.resolve(focus,in:monitor.archive).label,systemImage:"arrow.turn.down.right")
            .font(.headline).frame(maxWidth:.infinity,alignment:.leading).fixedSize(horizontal:false,vertical:true)
        Text(localized("Test a sample window here. The desktop bottle continues tracking your real activity.")).font(.callout).foregroundStyle(.secondary)
    }
}
