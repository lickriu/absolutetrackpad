import SwiftUI
import TrackpadCore

struct SettingsView: View {
    @ObservedObject var state: AppState

    private var mappingLocked: Bool { state.isOn || state.isBusy }

    var body: some View {
        VStack(spacing: 12) {
            header
            monitorPicker.disabled(mappingLocked)
            HStack(alignment: .top, spacing: 12) {
                trackpadEditor
                screenEditor
            }.disabled(mappingLocked)
            if let message = state.message {
                HStack(spacing: 8) {
                    Label(message, systemImage: "exclamationmark.circle")
                        .lineLimit(2).help(message)
                        .foregroundStyle(.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button("Dismiss") { state.message = nil }.controlSize(.small)
                }.font(.caption)
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(minWidth: SettingsWindowController.minimumContentSize.width,
               minHeight: SettingsWindowController.minimumContentSize.height)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 10) {
            Label("AbsoluteTrackpad", systemImage: "rectangle.and.hand.point.up.left")
                .font(.title2.weight(.semibold))
            Spacer()
            if state.isBusy { ProgressView().controlSize(.small) }
            if state.isOn {
                Text("Lift your fingers to use a mouse. Turn Off to edit.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Toggle(isOn: Binding(get: { state.isOn }, set: { state.setEnabled($0) })) {
                Text(state.isOn ? "On" : "Off").frame(width: 26)
            }.toggleStyle(.switch).fixedSize().disabled(state.isBusy)
        }
    }

    private var monitorPicker: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Target monitor").font(.headline)
                Picker("Target monitor", selection: Binding(
                    get: { state.configuration.displayID },
                    set: { if let id = $0 { state.selectDisplay(id) } }
                )) {
                    if state.selectedDisplay == nil {
                        Text("Choose a connected monitor").tag(state.configuration.displayID)
                    }
                    ForEach(Array(state.displays.enumerated()), id: \.element.id) { index, display in
                        Text("\(index + 1). \(display.name)").tag(Optional(display.id))
                    }
                }
                .labelsHidden()
                if let display = state.selectedDisplay {
                    Text("\(Int(display.bounds.width)) × \(Int(display.bounds.height)) pt")
                        .foregroundStyle(.secondary).monospacedDigit().font(.caption)
                } else if state.configuration.displayID != nil {
                    Text("Saved monitor is disconnected").font(.caption).foregroundStyle(.orange)
                }
            }.frame(width: 240, alignment: .leading)

            MonitorLayoutView(displays: state.displays, selectedID: state.configuration.displayID,
                              outputArea: state.configuration.outputArea, mappedPoint: mappedPreview,
                              onSelect: state.selectDisplay)
                .frame(height: 104)
        }
    }

    private var trackpadEditor: some View {
        editorPanel("Trackpad input", units: "Percent of trackpad",
                    resetTitle: "Whole Trackpad", reset: { state.setInput(.full) }) {
            AreaEditor(area: state.configuration.inputArea, surfaceAspect: state.deviceAspectRatio,
                       label: "Active trackpad area", contacts: state.snapshot.contacts,
                       ownerID: state.snapshot.ownerID, onChange: state.setInput)
            areaFields(state.configuration.inputArea, widthScale: 100, heightScale: 100, isInput: true)
        }
    }

    private var screenEditor: some View {
        editorPanel("Screen output", units: "Display points",
                    resetTitle: "Whole Monitor", reset: { state.setOutput(.full) }) {
            AreaEditor(area: state.configuration.outputArea, surfaceAspect: state.selectedDisplay?.aspectRatio ?? 16/10,
                       label: "Mapped screen area", mappedPoint: mappedPreview, onChange: state.setOutput)
            areaFields(state.configuration.outputArea, widthScale: state.selectedDisplay?.bounds.width ?? 1,
                       heightScale: state.selectedDisplay?.bounds.height ?? 1, isInput: false)
        }.disabled(state.selectedDisplay == nil)
    }

    private func editorPanel<Content: View>(_ title: String, units: String,
                                            resetTitle: String, reset: @escaping () -> Void,
                                            @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(units).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(resetTitle, action: reset).controlSize(.small)
            }
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor).opacity(0.6))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.1)))
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Drag a rectangle to move it. Drag a corner to resize it.")
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 14) {
                if state.accessibilityGranted {
                    Label("Accessibility granted", systemImage: "checkmark.shield")
                        .foregroundStyle(.secondary)
                } else {
                    Button("Allow Accessibility…", action: state.openAccessibility).controlSize(.small)
                }
                Spacer()
                Text("\(state.snapshot.contacts.count) contacts · \(state.snapshot.frameCount) frames")
                    .monospacedDigit().foregroundStyle(.secondary)
                    .help("Live input from the built-in trackpad")
                Spacer()
                Text("Emergency Off").foregroundStyle(.secondary)
                ShortcutRecorder(shortcut: state.configuration.shortcut, onChange: {
                    var value = state.configuration
                    value.shortcut = $0
                    state.update(value)
                }, onRecordingChange: state.setRecordingShortcut)
                    .fixedSize()
                    .disabled(mappingLocked)
            }.font(.caption)
        }
    }

    private var mappedPreview: Point? {
        guard let contact = state.snapshot.contacts.first(where: { $0.id == state.snapshot.ownerID }) ?? state.snapshot.contacts.first else { return nil }
        return PositionMapper(input: state.configuration.inputArea, output: state.configuration.outputArea,
                              display: Area(x: 0, y: 0, width: 10000, height: 10000)).map(contact.position).map { Point(x: $0.x/10000, y: $0.y/10000) }
    }

    private func areaFields(_ area: Area, widthScale: Double, heightScale: Double, isInput: Bool) -> some View {
        HStack(spacing: 10) {
            areaField("Width", value: area.width*widthScale) { metricEdit(area, key: 0, value: $0/widthScale, isInput: isInput) }
            areaField("Height", value: area.height*heightScale) { metricEdit(area, key: 1, value: $0/heightScale, isInput: isInput) }
            areaField("Center X", value: area.center.x*widthScale) { metricEdit(area, key: 2, value: $0/widthScale, isInput: isInput) }
            areaField("Center Y", value: area.center.y*heightScale) { metricEdit(area, key: 3, value: $0/heightScale, isInput: isInput) }
        }
    }

    private func areaField(_ label: String, value: Double, onChange: @escaping (Double) -> Void) -> some View {
        AreaNumberField(label: label, value: value, onCommit: onChange)
    }

    private func metricEdit(_ area: Area, key: Int, value: Double, isInput: Bool) {
        guard value.isFinite else { return }
        var changed = area
        switch key {
        case 0: changed.width = min(1, max(0.01, value))
        case 1: changed.height = min(1, max(0.01, value))
        case 2: changed.x = value-area.width/2
        default: changed.y = value-area.height/2
        }
        if key < 2 {
            changed.x = area.center.x-changed.width/2; changed.y = area.center.y-changed.height/2
        }
        if isInput { state.setInput(changed.bounded()) } else { state.setOutput(changed.bounded()) }
    }
}
