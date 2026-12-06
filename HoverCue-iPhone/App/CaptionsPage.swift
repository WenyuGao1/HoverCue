import SwiftUI

struct CaptionsPage: View {
    @EnvironmentObject private var model: MobileModel
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .subheadline) private var originalScale: Double = 1
    @ScaledMetric(relativeTo: .title3) private var translatedScale: Double = 1
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var followsLatest = true
    @State private var userScrolling = false
    let open: (MobileRoute) -> Void
    let begin: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                languageBar
                Divider()
                if model.phase == .live {
                    feed
                } else {
                    idle
                }
            }
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 20)

            // Reserve actual layout space for the controls. ScrollGeometry can
            // then measure the viewport without counting a covered safe-area inset.
            footer
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: model.phase) { _, phase in
            if phase != .live {
                followsLatest = true
                userScrolling = false
            } else { scrollToLatest() }
        }
    }

    private var languageBar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                languageButton
                Spacer(minLength: 0)
                status
            }
            VStack(alignment: .leading, spacing: 2) {
                languageButton
                status
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 3)
    }

    private var languageButton: some View {
        Button { open(.languages) } label: {
            HStack(spacing: 7) {
                Text(model.languagePair).font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if !model.busy {
                    Image(systemName: "chevron.down").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.busy)
        .accessibilityIdentifier("captions.languages")
    }

    @ViewBuilder private var status: some View {
        if model.phase == .live {
            Label {
                Text(model.l("Listening")).font(.caption)
            } icon: {
                Circle().fill(model.preferences.theme == .system ? Color.accentColor : model.preferences.theme.color)
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(.secondary)
        }
    }

    private var idle: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.l("Live captions"))
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("captions.title")
                Text(model.l("See original and translated captions for speech around you."))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if model.phase == .starting || model.phase == .stopping {
                    ProgressView(model.l(model.phase == .starting ? "Starting captions…" : "Stopping captions…"))
                        .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 22)
        }
        .defaultScrollAnchor(.center, for: .alignment)
    }

    private var feed: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if model.segments.isEmpty && model.interim.isEmpty {
                    Text(model.l("Waiting for speech…"))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 12)
                }
                ForEach(model.segments) { row in
                    let newest = row.id == model.segments.last?.id
                    VStack(alignment: .leading, spacing: 5) {
                        Text(row.sourceText)
                            .font(.system(size: model.preferences.originalSize * originalScale))
                            .foregroundStyle(model.preferences.originalInk.color(dark: colorScheme == .dark, original: true))
                            .textSelection(.disabled)
                        if let translated = row.translatedText {
                            Text(translated)
                                .font(.system(size: (model.preferences.translatedSize + (newest ? 2 : 0)) * translatedScale, weight: .semibold))
                                .foregroundStyle(model.preferences.translatedInk.color(dark: colorScheme == .dark, original: false))
                                .accessibilityIdentifier(newest ? "captions.latestText" : "captions.translation")
                        } else {
                            Text(model.l(model.failedSegments.contains(row.id) ? "Translation failed" : "Translating…"))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, newest ? 10 : 0)
                    .overlay(alignment: .leading) {
                        if newest {
                            Rectangle()
                                .fill(model.preferences.theme == .system ? Color.accentColor : model.preferences.theme.color)
                                .frame(width: 2)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.vertical, 12)
                    if !newest { Divider().accessibilityHidden(true) }
                }
                if !model.interim.isEmpty {
                    Text(model.interim)
                        .font(.system(size: model.preferences.originalSize * originalScale))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
            }
            .padding(.bottom, 5)
        }
        .accessibilityIdentifier("captions.feed")
        .defaultScrollAnchor(.bottom, for: .alignment)
        .scrollPosition($position)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
            if followsLatest { scrollToLatest() }
        }
        .onScrollPhaseChange { _, phase in
            switch phase {
            case .tracking, .interacting, .decelerating: userScrolling = true
            default: userScrolling = false
            }
        }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentSize.height - geometry.visibleRect.maxY <= 10
        } action: { _, atBottom in
            if atBottom { followsLatest = true }
            else if userScrolling || position.isPositionedByUser { followsLatest = false }
        }
        .onChange(of: model.segments) { _, _ in if followsLatest { scrollToLatest() } }
        .onChange(of: model.interim) { _, _ in if followsLatest { scrollToLatest() } }
    }

    private var footer: some View {
        VStack(spacing: 5) {
            if model.phase == .live, !followsLatest {
                HStack {
                    Button { scrollToLatest() } label: {
                        Label(model.l("Back to latest"), systemImage: "arrow.down.to.line")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .foregroundStyle(Color(uiColor: .systemBackground))
                            .background(Color.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("captions.backToLatest")
                    Spacer(minLength: 0)
                }
            }
            Divider()
            if let note = model.modeNotice {
                Text(model.l(note))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            interpretationControl
            Button {
                if model.phase == .live || model.phase == .starting { model.stop() }
                else { begin() }
            } label: {
                Label(model.l(model.busy ? "Stop captions" : "Start captions"),
                      systemImage: model.busy ? "stop.fill" : "play")
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 46)
                    .padding(.horizontal, 12)
                    .foregroundStyle(model.busy ? Color.primary : Color(uiColor: .systemBackground))
                    .background(model.busy ? Color(uiColor: .secondarySystemBackground) : Color.primary, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(model.phase == .stopping)
            .accessibilityIdentifier(model.busy ? "captions.stop" : "captions.start")
        }
        .padding(.vertical, 5)
        .frame(maxWidth: 640)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity)
        .background(Color(uiColor: .systemBackground))
    }

    private var interpretationControl: some View {
        Button { model.setInterpretation(!model.interpretation) } label: {
            HStack(spacing: 9) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.l("Interpretation")).font(.subheadline.weight(.semibold))
                        Text(model.l(interpretationStatus))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "headphones").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(model.interpretation ? activeTint : Color(uiColor: .systemGray4))
                    .frame(width: 51, height: 31)
                    .overlay(alignment: model.interpretation ? .trailing : .leading) {
                        Circle().fill(.white)
                            .frame(width: 25, height: 25)
                            .padding(.horizontal, 3)
                    }
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(model.l("Interpretation"))
        .accessibilityValue(model.l(model.interpretation ? "On" : "Off"))
        .accessibilityHint(model.l(interpretationStatus))
        .accessibilityAddTraits(.isToggle)
        .accessibilityIdentifier("captions.interpretation")
        .disabled(model.loadingVoices && model.voices.isEmpty && !model.interpretation)
    }

    private var activeTint: Color {
        model.preferences.theme == .system ? .accentColor : model.preferences.theme.color
    }

    private var interpretationStatus: String {
        if !model.interpretation { return "Show original and translated text" }
        return model.headphones ? "Read translations in headphones" : "Connect headphones to hear translations"
    }

    private func scrollToLatest() {
        followsLatest = true
        userScrolling = false
        position.scrollTo(edge: .bottom)
    }
}
