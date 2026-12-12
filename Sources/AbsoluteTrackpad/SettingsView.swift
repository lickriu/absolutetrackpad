import SwiftUI
import TrackpadCore

struct SettingsView: View {
    @ObservedObject var state: AppState

    private var locked: Bool { state.isOn || state.isBusy }

    var body: some View {
        VStack(spacing: 14) {
            header
            HStack(spacing: 16) {
                editor(.input)
                if state.selectedDisplay != nil {
                    editor(.output)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "display.trianglebadge.exclamationmark").font(.largeTitle)
                        Text("Choose a connected display").font(.headline)
                        Text("Your saved screen area is unchanged.").font(.callout)
                    }
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 16))
                }
            }
            .disabled(locked)
            .overlay {
                Image(systemName: "arrow.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 30, height: 30)
                    .background(Color(nsColor: .windowBackgroundColor), in: Circle())
                    .overlay(Circle().strokeBorder(.primary.opacity(0.09)))
                    .offset(y: -14)
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            if let message = state.message {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(message).lineLimit(2).help(message)
                    Spacer()
                    Button("Dismiss") { state.message = nil }.controlSize(.small)
                }.font(.callout)
            }
            footer
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(minWidth: SettingsWindowController.minimumContentSize.width,
               minHeight: SettingsWindowController.minimumContentSize.height)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "display").font(.system(size: 24)).foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 3) {
                    if state.displays.count == 1, let display = state.selectedDisplay {
                        Text(display.name).font(.headline).lineLimit(1)
                    } else {
                        Picker("Target display", selection: Binding(
                            get: { state.configuration.displayID },
                            set: { if let id = $0 { state.selectDisplay(id) } }
                        )) {
                            if state.selectedDisplay == nil {
                                Text("Choose a display").tag(state.configuration.displayID)
                            }
                            ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                                Text("\(index + 1). \(display.name)").tag(Optional(display.id))
                            }
                        }
                        .labelsHidden().frame(width: 210).disabled(locked)
                    }
                    if let display = state.selectedDisplay {
                        Text("\(String(Int(display.bounds.width))) × \(String(Int(display.bounds.height))) pt")
                            .foregroundStyle(.secondary).monospacedDigit().font(.caption)
                    } else {
                        Text("Display disconnected").font(.caption).foregroundStyle(.orange)
                    }
                }
            }
            Spacer(minLength: 0)
            if state.displays.count > 1 {
                MonitorLayoutView(displays: state.displays, selectedID: state.configuration.displayID,
                                  outputArea: state.configuration.outputArea,
                                  preview: state.preview, mapper: mapper, onSelect: state.selectDisplay)
                    .frame(maxWidth: 240).frame(height: 64).disabled(locked)
                Spacer(minLength: 0)
            }
            if state.isBusy { ProgressView().controlSize(.small) }
            Toggle("Absolute mode", isOn: Binding(get: { state.isOn }, set: state.setEnabled))
                .toggleStyle(.switch).fixedSize()
                .disabled(state.isBusy || (!state.isOn && state.selectedDisplay == nil))
        }
    }

    private var mapper: PositionMapper? {
        guard let display = state.selectedDisplay else { return nil }
        return PositionMapper(input: state.configuration.inputArea, output: state.configuration.outputArea,
                              display: display.bounds)
    }

    private func editor(_ side: MappingSide) -> some View {
        let input = side == .input
        let update = input ? state.setInput : state.setOutput
        let region = Binding(get: { input ? state.configuration.inputArea : state.configuration.outputArea },
                             set: update)
        let dimensions = state.selectedDisplay?.bounds
        let width = input ? 100 : dimensions?.width ?? 1
        let height = input ? 100 : dimensions?.height ?? 1
        return VStack(spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: input ? "rectangle.and.hand.point.up.left" : "cursorarrow")
                    .font(.system(size: 15, weight: .medium)).foregroundStyle(side.tint)
                    .accessibilityHidden(true)
                Text(side.title).font(.headline)
                if input { ContactCount(preview: state.preview) }
                Spacer()
                Button { update(.full) } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.borderless).font(.callout)
                .disabled(region.wrappedValue == .full)
                .accessibilityLabel(input ? "Reset trackpad area" : "Reset screen area")
                .help(input ? "Use the entire trackpad" : "Use the entire display")
            }
            AreaEditor(area: region.wrappedValue, surfaceAspect: input ? state.deviceAspectRatio : state.selectedDisplay?.aspectRatio ?? 1.6,
                       side: side, preview: state.preview, mapper: mapper, onChange: update)
            HStack(spacing: 8) {
                ForEach(Area.Measurement.allCases, id: \.self) { metric in
                    AreaNumberField(area: region, metric: metric, scale: metric.isHorizontal ? width : height,
                                    unit: input ? "%" : "pt")
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.8), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.primary.opacity(0.09)))
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if !state.accessibilityGranted {
                Button("Allow Accessibility…", action: state.openAccessibility).controlSize(.small)
                    .help("Allow cursor control in System Settings")
            }
            if state.isOn {
                Text("Lift your fingers to use a mouse. Turn off to edit.")
            } else {
                Text("Drag to move. Drag a corner to resize.")
            }
            Spacer(minLength: 0)
            Text("Emergency off")
            ShortcutRecorder(shortcut: state.configuration.shortcut, onChange: {
                var value = state.configuration
                value.shortcut = $0
                state.update(value)
            }, onRecordingChange: state.setRecordingShortcut)
                .fixedSize().disabled(locked)
        }
        .font(.callout).foregroundStyle(.secondary)
    }
}

private struct ContactCount: View {
    let preview: InputPreview

    var body: some View {
        let count = preview.snapshot.contacts.count
        Text(count == 1 ? "1 touch" : "\(count) touches")
            .foregroundStyle(.secondary).font(.caption).monospacedDigit()
            .help("\(preview.snapshot.frameCount) input frames")
    }
}

enum MappingSide {
    case input, output
    var title: String { self == .input ? "Trackpad" : "Screen" }
    var tint: Color { self == .input ? .blue : Color(red: 0.02, green: 0.63, blue: 0.56) }
}
