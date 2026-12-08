import AppKit
import SwiftUI
import RunCore

struct RunView: View {
    let environment: AppEnvironment
    @Bindable var proxy: RunViewProxy
    let titleBarHeight: CGFloat
    var onRun: (_ command: String, _ launchingNewAppInstance: Bool) -> Void
    var onCancel: () -> Void
    var onBrowse: () -> Void
    var onContentHeightChange: (CGFloat) -> Void

    private var settings: AppSettings { environment.settings }
    /// The narrowest the OK, Cancel and Browse buttons get; they all grow to fit the longest label.
    private static let minButtonLabelWidth: CGFloat = 50
    private static let openRowSpacing: CGFloat = 8

    /// The width of the widest of the OK, Cancel and Browse labels, which all three buttons take.
    @State private var buttonLabelWidth: CGFloat = Self.minButtonLabelWidth

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if settings.showCueText {
                descriptionText
            }
            VStack(alignment: .leading, spacing: 4) {
                openRow
                if settings.showExpansionSummary {
                    HStack(spacing: Self.openRowSpacing) {
                        // Indents the summary to line up with the command field, whatever the label's length.
                        openLabel.hidden()
                        ExpansionSummaryLabel(environment: environment, proxy: proxy)
                    }
                }
            }
            .zIndex(1)
            if settings.showButtons {
                Divider()
                buttonRow
            }
        }
        .padding(EdgeInsets(top: titleBarHeight + topPadding, leading: 16, bottom: bottomPadding, trailing: 16))
        .onGeometryChange(for: CGFloat.self) { geometry in
            geometry.size.height
        } action: { contentHeight in
            onContentHeightChange(contentHeight)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var topPadding: CGFloat {
        settings.showCueText ? 10 : 16
    }

    private var bottomPadding: CGFloat {
        settings.showButtons ? 12 : 16
    }

    private var descriptionText: some View {
        HStack(alignment: .center, spacing: 8) {
            runIcon
            Text(verbatim: settings.cueText)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var runIcon: some View {
        let size = settings.iconSize
        let glyphSize = size * settings.cueIconMode.glyphScale
        switch settings.cueIconMode {
        case .window, .terminal:
            if let name = settings.cueIconMode.systemImageName {
                Image(systemName: name)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.primary)
                    .frame(width: glyphSize, height: glyphSize)
                    .frame(width: size, height: size)
            }
        case .appFlat:
            // Template image: tinted with the primary label colour, so black in light mode and white in dark mode.
            Image("MenuBarIcon")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(.primary)
                .frame(width: glyphSize, height: glyphSize)
                .frame(width: size, height: size)
        case .app:
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        case .custom:
            if let data = settings.customCueIconData,
               let nsImage = NSImage(data: data) {
                Image(nsImage: nsImage)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            }
        case .none:
            EmptyView()
        }
    }

    private var openRow: some View {
        HStack(spacing: Self.openRowSpacing) {
            openLabel
                .accessibilityIdentifier(UITestingContract.openLabelIdentifier)

            RunCommandField(
                text: $proxy.command,
                configuration: commandFieldConfiguration,
                focusTrigger: proxy.focusTrigger,
                onRemoveHistory: environment.history.remove,
                onPreviewTextChange: proxy.setPreviewCommand,
                onSuggestionListVisibilityChange: proxy.setSuggestionListVisible,
                onSubmit: runCommand,
                onCancel: onCancel
            )
            .frame(height: 22)
            .zIndex(1)
        }
        .zIndex(1)
    }

    /// Never truncated: the command field gives up the room the label needs.
    private var openLabel: some View {
        Text("Open:")
            .font(.system(size: 13))
            .lineLimit(1)
            .fixedSize()
    }

    private var commandFieldConfiguration: CommandFieldView.Configuration {
        CommandFieldView.Configuration(
            history: environment.history.newestFirstEntries,
            visibleSuggestionLimit: settings.visibleSuggestionLimit,
            boldSuggestionCompletion: settings.boldSuggestionCompletion,
            suggestionEllipsisMode: settings.suggestionEllipsisMode,
            fileModeEnabled: settings.fileModeEnabled,
            directoryModeEnabled: settings.directoryModeEnabled,
            hiddenFileSuggestionMode: settings.hiddenFileSuggestionMode,
            isOnGlass: settings.liquidGlassEnabled
        )
    }

    private var buttonRow: some View {
        HStack(spacing: 8) {
            SettingsLink {
                Image(systemName: "gear")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Settings")
            Spacer()
            // Each label reports its natural width and is laid out as wide as the widest one,
            // so the three buttons are equally wide and none is truncated.
            HStack(spacing: 8) {
                OKButton(proxy: proxy, labelWidth: buttonLabelWidth, action: runCommand)
                Button {
                    onCancel()
                } label: {
                    Text("Cancel")
                        .lineLimit(1)
                        .sharingWidestLabelWidth(buttonLabelWidth)
                }
                .keyboardShortcut(.cancelAction)
                .controlSize(.regular)
                .accessibilityIdentifier(UITestingContract.cancelButtonIdentifier)
                Button {
                    onBrowse()
                } label: {
                    Text("Browse")
                        .lineLimit(1)
                        .sharingWidestLabelWidth(buttonLabelWidth)
                }
                .controlSize(.regular)
                .accessibilityIdentifier(UITestingContract.browseButtonIdentifier)
            }
            .onPreferenceChange(WidestButtonLabelWidthKey.self) { widestLabelWidth in
                buttonLabelWidth = max(Self.minButtonLabelWidth, ceil(widestLabelWidth))
            }
        }
    }

    private func runCommand() {
        let visibleCommand = proxy.visibleCommand
        let trimmed = visibleCommand.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        proxy.command = visibleCommand
        let modifierFlags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
        onRun(trimmed, modifierFlags.contains(.shift))
    }
}

/// The default button, observing Shift on its own so that modifier changes don't re-render the command field.
private struct OKButton: View {
    let proxy: RunViewProxy
    let labelWidth: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // Reserves room for the Shift symbol, so that the buttons don't resize while Shift is held.
                label(showingNewInstanceSymbol: true).hidden()
                label(showingNewInstanceSymbol: proxy.isShiftHeld)
            }
            .sharingWidestLabelWidth(labelWidth)
        }
        .keyboardShortcut(.defaultAction)
        .controlSize(.regular)
        .help("Hold Shift to launch a new instance of an app")
        .accessibilityIdentifier(UITestingContract.okButtonIdentifier)
        .accessibilityValue(Text(verbatim: proxy.isShiftHeld ? UITestingContract.okButtonNewInstanceValue : ""))
    }

    private func label(showingNewInstanceSymbol: Bool) -> some View {
        HStack(spacing: 4) {
            if showingNewInstanceSymbol {
                Image(systemName: "plus.rectangle.on.rectangle")
            }
            Text("OK")
                .lineLimit(1)
        }
    }
}

private struct WidestButtonLabelWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private extension View {
    /// Reports this label's natural width to `WidestButtonLabelWidthKey`, then lays it out `width` wide.
    func sharingWidestLabelWidth(_ width: CGFloat) -> some View {
        fixedSize()
            .background {
                GeometryReader { geometry in
                    Color.clear.preference(key: WidestButtonLabelWidthKey.self, value: geometry.size.width)
                }
            }
            .frame(width: width)
    }
}

/// What the command will open, observing it on its own so that typing doesn't re-render the command field.
private struct ExpansionSummaryLabel: View {
    let environment: AppEnvironment
    let proxy: RunViewProxy

    var body: some View {
        Text(verbatim: environment.resolver.expansion(of: proxy.commandToSummarize)?.localizedSummary ?? " ")
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(UITestingContract.expansionSummaryIdentifier)
    }
}

#Preview {
    @Previewable @State var proxy = RunViewProxy()
    RunView(
        environment: .isolated(),
        proxy: proxy,
        titleBarHeight: 28,
        onRun: { _, _ in },
        onCancel: { },
        onBrowse: { },
        onContentHeightChange: { _ in }
    )
    .frame(width: 420)
}
