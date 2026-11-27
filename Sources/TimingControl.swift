import SwiftUI

private final class DurationDraft: ObservableObject {
    @Published var text: String?
    @Published var invalid = false
    @Published private(set) var range = TideDuration.sliderRange
    var dragging = false

    init(seconds: Int) { include(seconds) }

    func include(_ seconds: Int) {
        if seconds > range.upperBound { range = range.lowerBound...seconds }
    }
    func clear() {
        if text != nil { text = nil }
        if invalid { invalid = false }
    }
}

struct TimingControl: View {
    let title: String
    @Binding var seconds: Int
    let save: () -> Void
    @FocusState private var focused: Bool
    @StateObject private var draft: DurationDraft

    init(_ title: String, seconds: Binding<Int>, save: @escaping () -> Void) {
        self.title = title
        _seconds = seconds
        self.save = save
        _draft = StateObject(wrappedValue:DurationDraft(seconds:seconds.wrappedValue))
    }

    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            HStack {
                Text(title)
                Spacer()
                TextField(localized("m:ss"),text:Binding(get:{draft.text ?? TideDuration.clock(seconds)},set:{
                    draft.text = $0
                    if draft.invalid { draft.invalid = false }
                }))
                    .labelsHidden().textFieldStyle(.roundedBorder).font(.body.monospacedDigit()).multilineTextAlignment(.trailing)
                    .frame(width:114).focused($focused).accessibilityLabel(localized("%@ input", title))
                    .help(localized("Enter at least one whole second. A longer duration extends the slider range."))
                    .onSubmit { commitText() }
                    .onExitCommand { draft.clear(); focused = false }
                    .onChange(of:focused) { editing in if !editing { commitText() } }
            }
            // A logarithmic scale leaves room for both short reminders and long focus sessions.
            let limits = draft.range
            let upper = log(Double(limits.upperBound))
            Slider(value:Binding(get:{log(Double(seconds))},set:{ position in
                let value = position >= upper ? limits.upperBound : TideDuration.roundedSeconds(exp(position)) ?? limits.upperBound
                setFromSlider(min(value,limits.upperBound))
            }),in:0...upper,onEditingChanged:{ active in
                draft.dragging = active
                if active { draft.clear(); focused = false }
                else { save() }
            })
                .labelsHidden().frame(maxWidth:.infinity)
                .accessibilityLabel(localized("%@ slider", title)).accessibilityValue(TideDuration.clock(seconds))
                .onMoveCommand { direction in
                    switch direction {
                    case .left, .down: nudge(increasing:false)
                    case .right, .up: nudge(increasing:true)
                    @unknown default: break
                    }
                }
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: nudge(increasing:true)
                    case .decrement: nudge(increasing:false)
                    @unknown default: break
                    }
                }
            HStack {
                Text(TideDuration.scaleLabel(limits.lowerBound))
                Spacer()
                Text(TideDuration.scaleLabel(limits.upperBound))
            }.font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
            if draft.invalid {
                Text(localized("Enter at least one whole second, such as 90s or 1:30."))
                    .font(.callout).foregroundStyle(.red).fixedSize(horizontal:false,vertical:true)
            }
        }.padding(.vertical,3)
        .onChange(of:seconds) { draft.include($0) }
        .onDisappear {
            commitText()
            if draft.dragging { draft.dragging = false; save() }
        }
    }

    private func setFromSlider(_ value: Int) {
        draft.clear()
        guard value != seconds else { return }
        seconds = value
        if !draft.dragging { save() }
    }

    private func nudge(increasing: Bool) {
        if increasing && seconds < draft.range.upperBound { setFromSlider(seconds + 1) }
        if !increasing && seconds > 1 { setFromSlider(seconds - 1) }
    }

    private func commitText() {
        guard let text = draft.text else { return }
        guard let duration = TideDuration.parse(text) else { draft.invalid = true; return }
        draft.include(duration)
        seconds = duration
        draft.clear()
        save()
    }
}
