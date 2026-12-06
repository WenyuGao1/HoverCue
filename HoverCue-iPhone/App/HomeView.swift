import SwiftUI

enum MobileRoute: Hashable {
    case languages, resources, mode, voice, terminology, appearance, language, theme, history, sessions
    case session(String)
}

struct HomeView: View {
    @EnvironmentObject private var model: MobileModel
    @State private var path: [MobileRoute] = []
    @State private var settings = false
    @State private var drawer = false
    @State private var selectingMicrophone = false
    @State private var windowControlClearance: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GeometryReader { window in
            // Keep a phone-sized content pane when both columns are visible.
            let showsSidebar = verticalSizeClass == .regular && window.size.width >= 560
            HStack(spacing: 0) {
                if showsSidebar {
                    sidebar(isDrawer: false)
                        .frame(width: 184)
                        .background(Color(uiColor: .secondarySystemBackground))
                    Divider().accessibilityHidden(true)
                }
                NavigationStack(path: $path) {
                    rootPage(showsSidebar: showsSidebar)
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(for: MobileRoute.self) { route in
                            destination(route)
                                .navigationTitle("HoverCue")
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar(.visible, for: .navigationBar)
                        }
                }
                .confirmationDialog(model.l("Choose audio input"), isPresented: $selectingMicrophone, titleVisibility: .visible) {
                    Button(model.l("Use device microphone")) { model.chooseMicrophoneAndStart() }
                        .accessibilityIdentifier("choose.microphone")
                    Button(model.l("Cancel"), role: .cancel) {}
                }
                .alert(model.l("HoverCue"), isPresented: Binding(
                    get: { model.notice != nil }, set: { if !$0 { model.dismissNotice() } }
                )) {
                    Button(model.l("OK")) { model.dismissNotice() }
                } message: {
                    if let notice = model.notice { Text(model.l(notice)) }
                }
            }
            .padding(.top, windowControlClearance)
            .background(WindowControlClearance(extraTopInset: $windowControlClearance))
            .onChange(of: showsSidebar) { _, expanded in
                if expanded { drawer = false }
            }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
    }

    private func rootPage(showsSidebar: Bool) -> some View {
        let showsDrawer = drawer && !showsSidebar
        return ZStack(alignment: .leading) {
            VStack(spacing: 0) {
                toolbar(showsMenu: !showsSidebar)
                if settings {
                    SettingsPage(open: open)
                } else {
                    CaptionsPage(open: open, begin: begin)
                }
            }
            .accessibilityHidden(showsDrawer)
            if showsDrawer {
                Color.black.opacity(0.27)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
                    .onTapGesture { setDrawer(false) }
                GeometryReader { space in
                    sidebar(isDrawer: true)
                        .frame(width: min(292, space.size.width * 0.79))
                        .background(Color(uiColor: .secondarySystemBackground).ignoresSafeArea())
                        .accessibilityAddTraits(.isModal)
                }
                .transition(.move(edge: .leading))
                .zIndex(1)
            }
        }
    }

    private func toolbar(showsMenu: Bool) -> some View {
        HStack {
            if showsMenu { drawerButton }
            Spacer(minLength: 0)
            Text("HoverCue").font(.headline).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if showsMenu {
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 10)
        .padding(.bottom, 3)
    }

    private var drawerButton: some View {
        Button { setDrawer(!drawer) } label: {
            VStack(alignment: .leading, spacing: 5) {
                Capsule().frame(width: 21, height: 2)
                Capsule().frame(width: 14, height: 2)
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.l(drawer ? "Close sidebar" : "Open sidebar"))
        .accessibilityIdentifier(drawer ? "drawer.close" : "drawer.open")
    }

    private func sidebar(isDrawer: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            if isDrawer { drawerButton }
            sidebarItem("Live captions", icon: "captions.bubble", showingSettings: false)
            sidebarItem("Settings", icon: "gearshape", showingSettings: true)
            Spacer(minLength: 12)
            Divider()
            HStack(spacing: 9) {
                Image("BrandIcon").resizable().scaledToFit().frame(width: 29, height: 29)
                    .accessibilityHidden(true)
                Text("HoverCue").font(.headline)
            }
            .padding(.vertical, 10)
        }
        .padding(.horizontal, 13)
        .padding(.top, isDrawer ? 0 : 12)
        .frame(maxHeight: .infinity)
    }

    private func sidebarItem(_ title: String, icon: String, showingSettings: Bool) -> some View {
        Button {
            settings = showingSettings
            path.removeAll()
            setDrawer(false)
        } label: {
            Label(model.l(title), systemImage: icon)
                .font(settings == showingSettings ? .body.weight(.semibold) : .body)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 10)
                .background(settings == showingSettings ? Color.primary.opacity(0.07) : .clear, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(showingSettings ? "drawer.settings" : "drawer.captions")
        .accessibilityAddTraits(settings == showingSettings ? .isSelected : [])
    }

    private func setDrawer(_ value: Bool) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { drawer = value }
    }

    private func open(_ route: MobileRoute) { path.append(route) }

    private func begin() {
        if !model.resourcesReady { open(.resources) }
        else if !model.microphoneSelected { selectingMicrophone = true }
        else { model.start() }
    }

    @ViewBuilder private func destination(_ route: MobileRoute) -> some View {
        switch route {
        case .languages: LanguagePage()
        case .resources: ResourcesPage()
        case .mode: ModePage()
        case .voice: VoicePage()
        case .terminology: TermsPage()
        case .appearance: AppearancePage()
        case .language: AppLanguagePage()
        case .theme: ThemePage()
        case .history: HistorySettingsPage(history: model.history, open: open)
        case .sessions: SessionListPage(history: model.history, open: open)
        case .session(let id): SessionPage(id: id, history: model.history) {
            if path.last == .session(id) { path.removeLast() }
        }
        }
    }
}

private struct WindowControlClearance: UIViewRepresentable {
    @Binding var extraTopInset: CGFloat

    func makeUIView(context: Context) -> MeasurementView {
        MeasurementView()
    }

    func updateUIView(_ view: MeasurementView, context: Context) {
        view.onChange = { inset in extraTopInset = inset }
        view.setNeedsLayout()
    }

    final class MeasurementView: UIView {
        var onChange: ((CGFloat) -> Void)?
        private let marker = UILayoutGuide()
        private var reportedInset: CGFloat = 0

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            addLayoutGuide(marker)
            let cornerSafeArea = layoutGuide(for: .safeArea(cornerAdaptation: .vertical))
            NSLayoutConstraint.activate([
                marker.topAnchor.constraint(equalTo: cornerSafeArea.topAnchor),
                marker.leadingAnchor.constraint(equalTo: leadingAnchor),
                marker.widthAnchor.constraint(equalToConstant: 0),
                marker.heightAnchor.constraint(equalToConstant: 0)
            ])
        }

        required init?(coder: NSCoder) { return nil }

        override func layoutSubviews() {
            super.layoutSubviews()
            // SwiftUI already avoids the ordinary safe area. Reserve only the space
            // that UIKit adds for window controls at the top of this view.
            let inset = max(0, marker.layoutFrame.minY - safeAreaInsets.top)
            guard onChange != nil, inset != reportedInset else { return }
            reportedInset = inset
            Task { @MainActor [weak self] in
                guard let self, self.reportedInset == inset else { return }
                self.onChange?(inset)
            }
        }
    }
}

extension MobileModel {
    func l(_ key: String) -> String { preferences.appLanguage.localized(key) }

    var languagePair: String {
        preferences.sourceSelection.terminologyDisplayName(in: preferences.appLanguage)
        + " → " + preferences.targetSelection.terminologyDisplayName(in: preferences.appLanguage)
    }
}
