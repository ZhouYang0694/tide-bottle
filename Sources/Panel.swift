import SwiftUI

struct PetSettings: View {
    @ObservedObject var monitor: TideMonitor
    @ObservedObject var prefs: PetPreferences
    let assets: PetAssets
    let ruleForm: RuleForm
    let importFish: () -> Void
    let playDemo: () -> Void
    let resetPosition: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var aqua: Color { scheme == .dark ? Color(red:0.49,green:0.85,blue:0.79) : Color(red:0.12,green:0.44,blue:0.42) }
    private var sidebarInk: Color { scheme == .dark ? Color(white:0.94) : Color(red:0.10,green:0.16,blue:0.17) }

    var body: some View {
        ZStack {
            SettingsBackdrop()
            HStack(alignment:.top,spacing:4) {
                sidebar.frame(width:166).settingsGlass().padding(.leading,12).padding(.vertical,12)
                VStack(alignment:.leading,spacing:0) {
                    Text(pageTitle).font(.system(size:25,weight:.bold)).padding(.horizontal,23).padding(.top,18)
                    Group {
                        switch prefs.settingsTab {
                        case 0: appearance
                        case 1: tide
                        default:
                            if monitor.archive.isLeisure { leisure }
                            else { WindowSettings(monitor:monitor,form:ruleForm) }
                        }
                    }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                    HStack(spacing:7) {
                        Image(systemName:monitor.archive.isLeisure ? "sparkles" : "water.waves").foregroundStyle(aqua)
                        Text(liveStatus).lineLimit(1)
                        Spacer()
                        if !monitor.archive.isLeisure {
                            Button(action:playDemo) {
                                Label(monitor.previewStart == nil ? localized("Preview a tide cycle") : localized("End preview"),
                                      systemImage:monitor.previewStart == nil ? "play.fill" : "stop.fill").foregroundStyle(sidebarInk)
                            }.glassControl().controlSize(.small)
                        }
                    }.font(.callout).foregroundStyle(.secondary).padding(.horizontal,23).frame(height:43)
                }
            }
        }.tint(aqua).frame(minWidth:650,minHeight:460)
        .onChange(of:monitor.modeRevision) { _ in ruleForm.dismiss() }
    }

    private var pageTitle: String {
        switch prefs.settingsTab {
        case 0: return localized("Bottle & fish")
        case 1: return localized("Tide & reminders")
        default: return monitor.archive.isLeisure ? localized("Play mode") : localized("Work profiles")
        }
    }
    private var sidebar: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack(spacing:8) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:32,height:32)
                Text(localized("Tide Bottle")).font(.headline).foregroundStyle(sidebarInk)
            }.padding(.leading,5).padding(.vertical,13)
            nav(2,monitor.archive.isLeisure ? localized("Play mode") : localized("Work profiles"),monitor.archive.isLeisure ? "sparkles" : "rectangle.stack")
            nav(0,localized("Bottle & fish"),"fish")
            nav(1,localized("Tide & reminders"),"water.waves")
            Spacer()
            Rectangle().fill(sidebarInk.opacity(0.15)).frame(height:1).padding(.horizontal,6).padding(.bottom,4)
            Button {
                prefs.settingsTab = 2
                monitor.toggleLeisure()
            } label: {
                HStack(spacing:8) {
                    Image(systemName:monitor.archive.isLeisure ? "arrow.uturn.backward.circle" : "bubble.left.and.bubble.right")
                        .frame(width:20).foregroundStyle(aqua)
                    Text(monitor.archive.isLeisure ? localized("Back to work") : localized("Enter play mode")).fontWeight(.medium).foregroundStyle(sidebarInk)
                    Spacer()
                }.padding(9).contentShape(Rectangle())
            }.buttonStyle(.plain).help(monitor.archive.isLeisure ? localized("Resume your last work profile") : localized("Pause window detection and timing while the fish plays with bubbles"))
        }.padding(9)
    }
    private func nav(_ tag: Int,_ title: String,_ icon: String) -> some View {
        let selected = prefs.settingsTab == tag
        return Button { prefs.settingsTab = tag } label: {
            HStack(spacing:8) {
                Image(systemName:icon).frame(width:20).foregroundStyle(aqua)
                Text(title).fontWeight(selected ? .semibold : .regular).foregroundStyle(sidebarInk)
                Spacer()
            }.padding(.horizontal,9).frame(height:34)
                .background(selected ? aqua.opacity(scheme == .dark ? 0.22 : 0.13) : .clear,in:RoundedRectangle(cornerRadius:10))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var leisure: some View {
        VStack(spacing:9) {
            Spacer(minLength:0)
            TimelineView(.animation(minimumInterval:PetDrawing.frameInterval,paused:reduceMotion)) { clock in
                Canvas { context,size in
                    context.withCGContext { c in
                        let time = monitor.leisureStart.map { clock.date.timeIntervalSince($0) } ?? 0
                        PetDrawing.draw(c,in:size,glass:assets.glass(prefs.appearance.bottle),fish:assets.fish(prefs.appearance.fish),
                                        height:monitor.archive.meter.height,phase:time*1.35,pulse:nil,now:clock.date,
                                        jumpEnabled:false,reduceMotion:reduceMotion,playTime:time)
                    }
                }
            }.frame(width:155,height:202).accessibilityHidden(true)
            Text(localized("Your fish is playing with bubbles")).font(.title3.bold())
            Text(localized("Window detection and the tide timer are paused.")).foregroundStyle(.secondary)
            Button(localized("Return to “%@”", monitor.archive.activeProfile.displayName)) { monitor.toggleLeisure() }
                .buttonStyle(.borderedProminent).padding(.top,7)
            Spacer(minLength:12)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    private var appearance: some View {
        Form {
            Section {
                HStack(spacing:20) {
                    Canvas { context,size in
                        context.withCGContext { c in
                            PetDrawing.draw(c,in:size,glass:assets.glass(prefs.appearance.bottle),fish:assets.fish(prefs.appearance.fish),
                                            height:1.95,phase:1.1,pulse:nil,now:.distantPast,
                                            jumpEnabled:false,reduceMotion:true)
                        }
                    }.frame(width:104,height:139).accessibilityHidden(true)
                    VStack(alignment:.leading,spacing:13) {
                        Picker(localized("Bottle"),selection:$prefs.appearance.bottle) {
                            ForEach(BottleSkin.allCases) { skin in Text(skin.rawValue+"  "+skin.name).tag(skin) }
                        }
                        Picker(localized("Fish"),selection:$prefs.appearance.fish) {
                            ForEach(FishSkin.allCases.filter { $0 != .custom || assets.hasCustom }) { fish in Text(fish.name).tag(fish) }
                        }
                        Button(localized("Import a fish…"),action:importFish).controlSize(.small)
                            .help(localized("Choose a PNG or WebP image with a transparent background."))
                    }
                }.padding(.vertical,2)
            }
            Section {
                HStack(spacing:12) {
                    Text(localized("Bottle height")); Slider(value:$prefs.appearance.height,in:84...230,step:2)
                        .accessibilityLabel(localized("Bottle height"))
                    Text("\(Int(prefs.appearance.height)) pt").monospacedDigit().foregroundStyle(.secondary).frame(width:49,alignment:.trailing)
                }
                HStack { Text(localized("Desktop position")); Spacer(); Button(localized("Reset to bottom right"),action:resetPosition) }
                Picker(localized("App language"),selection:$prefs.interfaceLanguage) {
                    ForEach(InterfaceLanguage.allCases,id:\.self) { language in Text(language.title).tag(language) }
                }
            } footer: {
                VStack(alignment:.leading,spacing:3) {
                    Text(localized("Quit and reopen Tide Bottle to apply the language setting."))
                    Text(localized("Drag the glass to move it. Double-click for settings or right-click to preview a tide cycle."))
                }
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
    }

    private var tide: some View {
        Form {
            Section {
                TimingControl(localized("Low tide to the third mark"),seconds:Binding(get:{monitor.archive.pace.fullSeconds},set:{
                    monitor.setTiming(TideTiming(fullSeconds:$0,ebbSeconds:monitor.archive.pace.ebbSeconds),saving:false)
                }),save:monitor.saveTiming)
                TimingControl(localized("Ebb by one mark"),seconds:Binding(get:{monitor.archive.pace.ebbSeconds},set:{
                    monitor.setTiming(TideTiming(fullSeconds:monitor.archive.pace.fullSeconds,ebbSeconds:$0),saving:false)
                }),save:monitor.saveTiming)
            } footer: {
                VStack(alignment:.leading,spacing:3) {
                    Text(localized("Use whole seconds. Enter 90, 1:30 or 1m 30s, then press Return."))
                    Text(localized("The marks are reached at %1$@. Overflow begins %2$@ later.", monitor.archive.pace.markTimes.map(TideDuration.clock).joined(separator:localized(", ")), TideDuration.clock(monitor.archive.pace.timeAboveThirdMark)))
                }
            }
            Section {
                HStack {
                    Picker(localized("Mark sound"),selection:Binding(get:{monitor.archive.sound},set:monitor.chooseSound)) {
                        ForEach(TideSound.allCases,id:\.self) { sound in Text(sound.name).tag(sound) }
                    }
                    Button(localized("Play sound")) { monitor.audition() }.disabled(monitor.archive.sound == .silent)
                }
                Toggle(localized("Jump at the third mark and keep jumping at overflow"),isOn:$prefs.appearance.jump)
            }
            Section {
                HStack {
                    Text(monitor.archive.recent.map { $0.app.displayName+" · "+clockText($0.seconds) } ?? (monitor.corrected ? localized("Counted as work") : localized("No recent rising tide")))
                        .lineLimit(1).foregroundStyle(.secondary)
                    Spacer()
                    Button(localized("Count as work")) { monitor.correctVisit() }.disabled(monitor.archive.recent == nil || monitor.archive.isLeisure)
                }
                HStack {
                    Text(monitor.restRemaining > 0 ? localized("%@ remaining", clockText(monitor.restRemaining,roundUp:true)) : localized("Pause the tide timer"))
                    Spacer()
                    Button(monitor.restRemaining > 0 ? localized("End break") : localized("Take a 5-minute break")) { monitor.toggleRest() }.disabled(monitor.archive.isLeisure)
                }
            }
        }.formStyle(.grouped).scrollContentBackground(.hidden)
    }
    private var liveStatus: String {
        if monitor.archive.isLeisure { return localized("Playing · work water level saved") }
        if monitor.previewStart != nil { return localized("Previewing a tide cycle") }
        if monitor.restRemaining > 0 { return localized("On a break") }
        if monitor.archive.meter.atBrim && monitor.session.role != .falling { return localized("The bottle is overflowing") }
        switch monitor.session.role {
        case .rising: return localized("The tide is rising")
        case .falling: return localized("The tide is falling")
        case nil: return localized("The tide is steady")
        }
    }
}
