import SwiftUI

private struct WindowMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct SettingsBackdrop: View {
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            if solid { Color(nsColor:.windowBackgroundColor) }
            else {
                WindowMaterial()
                Color(nsColor:.windowBackgroundColor).opacity(scheme == .dark ? 0.46 : 0.57)
                RadialGradient(colors:[Color.teal.opacity(scheme == .dark ? 0.29 : 0.23),.clear],
                               center:.topLeading,startRadius:0,endRadius:430)
                RadialGradient(colors:[Color.cyan.opacity(0.12),.clear],
                               center:.bottomTrailing,startRadius:0,endRadius:330)
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct SettingsGlass: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:21,style:.continuous)
        if solid {
            content.background(Color(nsColor:.controlBackgroundColor),in:shape)
                .overlay(shape.strokeBorder(.primary.opacity(0.16)))
        } else if #available(macOS 26.0, *) {
            content.glassEffect(.regular,in:shape)
                .background(.white.opacity(scheme == .dark ? 0.035 : 0.20),in:shape)
                .overlay(shape.strokeBorder(LinearGradient(colors:[.white.opacity(scheme == .dark ? 0.23 : 0.68),
                    .white.opacity(0.07),.teal.opacity(0.14)],startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:0.8)
                    .allowsHitTesting(false))
        } else {
            content.background(.regularMaterial,in:shape)
                .overlay(shape.strokeBorder(.white.opacity(0.25)))
        }
    }
}

extension View {
    func settingsGlass() -> some View { modifier(SettingsGlass()) }
    @ViewBuilder func glassControl() -> some View {
        if #available(macOS 26.0, *) { self.buttonStyle(.glass) }
        else { self.buttonStyle(.bordered) }
    }
}
