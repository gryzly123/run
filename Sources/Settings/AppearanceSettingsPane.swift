import AppKit
import SwiftUI

struct AppearanceSettingsPane: View {
    @Environment(AppEnvironment.self) private var environment
    private var settings: AppSettings { environment.settings }

    var body: some View {
        @Bindable var settings = self.settings
        Form {
            Section("Theme") {
                Picker("Mode", selection: $settings.appearanceMode) {
                    ForEach(AppearanceMode.allCases, id: \.self) { mode in
                        Text(verbatim: mode.localizedName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("Liquid Glass", isOn: $settings.liquidGlassEnabled)
            }
            Section("Window") {
                LabeledContent {
                    TextField(
                        "Window title",
                        text: $settings.customWindowTitle,
                        prompt: Text(verbatim: AppSettings.defaultWindowTitle)
                    )
                    .labelsHidden()
                    .frame(width: 160)
                } label: {
                    DescribedLabel("Window title", description: "Leave empty to use the default title.")
                }
                // A pop-up menu rather than segments: four segments don't fit beside the label in every language.
                DescribedMenuPicker(
                    "Position",
                    selection: $settings.windowPlacement,
                    name: \.localizedName,
                    description: \.localizedDescription
                )
            }
            Section("Layout") {
                Toggle(isOn: $settings.showButtons) {
                    DescribedLabel("Show Buttons", description: "Enter and Escape keys can be used in place of OK and Cancel buttons. The settings window can be opened from the tray icon.")
                }
                Toggle(isOn: $settings.showExpansionSummary) {
                    DescribedLabel("Show command expansion", description: "Displays what the typed command will open, with aliases and app names expanded, under the command text field.")
                }
                Toggle("Show cue", isOn: $settings.showCueText)
            }
            if settings.showCueText {
                Section("Cue") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Custom Cue text")
                        TextField(
                            "Custom Cue text",
                            text: $settings.customCueText,
                            prompt: Text(verbatim: CueText.automaticText(for: settings.launchModes)),
                            axis: .vertical
                        )
                        .labelsHidden()
                        .lineLimit(2...4)
                    }
                    Picker("Cue icon", selection: $settings.cueIconMode) {
                        ForEach(CueIconMode.allCases, id: \.self) { mode in
                            Text(verbatim: mode.localizedName).tag(mode)
                        }
                    }
                    .pickerStyle(.menu)
                    if settings.cueIconMode == .custom {
                        HStack {
                            Spacer()
                            Button("Set Custom Image…") { pickCustomIcon() }
                        }
                    }
                    LabeledContent {
                        HStack(spacing: 8) {
                            Slider(value: $settings.iconSize, in: 32...60, step: 1)
                                .frame(width: 120)
                            Text("\(Int(settings.iconSize)) pt", comment: "Icon size in points. The placeholder is a number")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .frame(width: 36, alignment: .trailing)
                        }
                    } label: {
                        Text("Icon size")
                    }
                    .disabled(settings.cueIconMode == .none)
                }
            }
        }
        .settingsPaneLayout()
    }

    private func pickCustomIcon() {
        let panel = NSOpenPanel()
        panel.title = String(localized: "Choose an Icon Image")
        panel.allowedContentTypes = [.png, .jpeg, .gif, .tiff, .bmp]
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let nsImage = NSImage(contentsOf: url),
              let data = nsImage.scaledPNGData(maxSide: 256) else { return }
        settings.customCueIconData = data
    }
}

private extension NSImage {
    func scaledPNGData(maxSide: CGFloat) -> Data? {
        guard let source = cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        let srcW = CGFloat(source.width)
        let srcH = CGFloat(source.height)
        let scale = maxSide / max(srcW, srcH)
        let targetW = Int((srcW * scale).rounded())
        let targetH = Int((srcH * scale).rounded())

        guard let ctx = CGContext(
            data: nil,
            width: targetW,
            height: targetH,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        ctx.interpolationQuality = .high
        ctx.draw(source, in: CGRect(x: 0, y: 0, width: targetW, height: targetH))

        guard let scaled = ctx.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: scaled).representation(using: .png, properties: [:])
    }
}
