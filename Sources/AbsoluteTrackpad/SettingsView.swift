import SwiftUI
import TrackpadCore

struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(alignment: .top, spacing: 22) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        displayCard
                        trackpadCard
                    }.padding(.bottom, 12)
                }.scrollIndicators(.hidden)
                sidebar.frame(width: 245)
            }.padding(24)
            Divider()
            HStack {
                Label("Settings saved automatically", systemImage: "checkmark.circle").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("Input: % of trackpad  ·  Output: display points").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal, 24).padding(.vertical, 12)
        }
        .frame(minWidth: 900, minHeight: 650)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "rectangle.and.hand.point.up.left").font(.system(size: 27)).foregroundStyle(.tint)
                .frame(width: 48, height: 48).background(Color.accentColor.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text("AbsoluteTrackpad").font(.title2.weight(.semibold))
                Text("Your trackpad. A fixed place on screen.").foregroundStyle(.secondary)
            }
            Spacer()
            if state.isBusy { ProgressView().controlSize(.small) }
            Toggle(isOn: Binding(get: { state.isOn }, set: { state.setEnabled($0) })) {
                Text(state.isOn ? "On" : "Off").font(.headline).frame(width: 26)
            }.toggleStyle(.switch).fixedSize().disabled(state.isBusy)
        }.padding(.horizontal, 24).padding(.vertical, 18)
    }

    private var displayCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardHeading("Display mapping", subtitle: "Click a monitor to choose where your trackpad points.", icon: "display", number: "01")
            MonitorLayoutView(displays: state.displays, selectedID: state.configuration.displayID,
                              outputArea: state.configuration.outputArea, mappedPoint: mappedPreview,
                              onSelect: state.selectDisplay)
            HStack {
                Text("Arrangement follows macOS Displays settings.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 5) {
                    Capsule().fill(.secondary).frame(width: 16, height: 3)
                    Text("Main display")
                }.font(.caption).foregroundStyle(.secondary)
            }
            Picker("Target", selection: Binding<UInt32>(get: { state.configuration.displayID ?? 0 }, set: { state.selectDisplay($0) })) {
                if state.selectedDisplay == nil { Text("Select a connected monitor").tag(state.configuration.displayID ?? 0) }
                ForEach(state.displays) { display in
                    Text(monitorTitle(display)).tag(display.id)
                }
            }
            if state.selectedDisplay == nil {
                Label("The saved monitor is disconnected. Select a connected monitor to continue.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text("Mapped area on selected monitor").font(.caption.weight(.medium)).foregroundStyle(.secondary)
            AreaEditor(area: state.configuration.outputArea, surfaceAspect: state.selectedDisplay?.aspectRatio ?? 16/10,
                       lockedRatio: nil, label: "Mapped screen area", mappedPoint: mappedPreview, onChange: state.setOutput)
                .frame(maxHeight: 150).disabled(state.selectedDisplay == nil)
            areaFields(state.configuration.outputArea, widthScale: state.selectedDisplay?.bounds.width ?? 1,
                       heightScale: state.selectedDisplay?.bounds.height ?? 1, isInput: false)
                .disabled(state.selectedDisplay == nil)
            HStack {
                Text("Drag the area to move it. Drag a corner to resize.").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Whole Monitor") { state.setOutput(.full) }.controlSize(.small).disabled(state.selectedDisplay == nil)
            }
        }.padding(18).background(cardBackground).disabled(state.isOn || state.isBusy)
    }

    private func monitorTitle(_ display: DisplayInfo) -> String {
        let number = (state.displays.firstIndex(where: { $0.id == display.id }) ?? 0) + 1
        return "\(number): \(display.name) — \(Int(display.bounds.width)) × \(Int(display.bounds.height)) pt"
    }

    private var trackpadCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            cardHeading("Trackpad area", subtitle: "Choose the surface you want to use.", icon: "rectangle", number: "02")
            AreaEditor(area: state.configuration.inputArea, surfaceAspect: state.deviceAspectRatio,
                       lockedRatio: state.configuration.lockAspectRatio ? inputRatio : nil,
                       label: "Active trackpad area", contacts: state.snapshot.contacts, ownerID: state.snapshot.ownerID, onChange: state.setInput)
                .frame(maxHeight: 174)
            areaFields(state.configuration.inputArea, widthScale: 100, heightScale: 100, isInput: true)
            HStack {
                Toggle("Lock aspect ratio to display mapping", isOn: Binding(get: { state.configuration.lockAspectRatio }, set: {
                    var value = state.configuration; value.lockAspectRatio = $0; state.update(value)
                })).toggleStyle(.checkbox).font(.caption)
                Spacer()
                Button("Maximize") {
                    let area = state.configuration.lockAspectRatio ? Area.full.fitting(aspectRatio: destinationRatio, surfaceAspectRatio: state.deviceAspectRatio) : .full
                    state.setInput(area)
                }.controlSize(.small)
            }
        }.padding(18).background(cardBackground).disabled(state.isOn || state.isBusy)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Circle().fill(state.isOn ? .green : Color.secondary.opacity(0.5)).frame(width: 8, height: 8)
                    Text(state.isOn ? "Absolute mode is On" : "Absolute mode is Off").font(.headline)
                }
                Text(state.isOn ? "Lift your fingers to use a mouse. Turn Off to edit your mapping." : "Your trackpad works normally. Enable absolute mode when you’re ready to play.")
                    .font(.callout).foregroundStyle(.secondary)
                if let message = state.message {
                    Text(message).font(.caption).foregroundStyle(.orange).textSelection(.enabled)
                    Button("Dismiss") { state.message = nil }.controlSize(.small)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Label("Accessibility", systemImage: state.accessibilityGranted ? "checkmark.shield" : "hand.raised").font(.headline)
                Text(state.accessibilityGranted ? "Permission granted" : "Allow pointer control to enable absolute mode.").font(.caption).foregroundStyle(.secondary)
                if !state.accessibilityGranted {
                    Button("Open Accessibility Settings…", action: state.openAccessibility).controlSize(.small)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Label("Emergency Off", systemImage: "keyboard").font(.headline)
                ShortcutRecorder(shortcut: state.configuration.shortcut, onChange: {
                    var value = state.configuration; value.shortcut = $0; state.update(value)
                }, onRecordingChange: { state.setRecordingShortcut($0) }).disabled(state.isOn || state.isBusy)
                Text("Works globally, including while osu! is focused.").font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Label("Live input", systemImage: "dot.radiowaves.left.and.right").font(.headline)
                metric("Device", "Built-in trackpad")
                metric("Contacts", "\(state.snapshot.contacts.count)")
                metric("Frames received", "\(state.snapshot.frameCount)")
                if state.knowsDeviceSize { metric("Surface", String(format: "%.1f × %.1f mm", state.deviceWidth, state.deviceHeight)) }
                Text("Green marks the controlling finger. Blue marks other touches.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                Label("osu!lazer", systemImage: "cursorarrow.motionlines").font(.headline)
                Text("Start with High precision mouse Off. Use keyboard keys for hits.").font(.caption).foregroundStyle(.secondary)
                Text("Gestures and tapping are temporarily disabled while On. Your original settings return when Off.").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14).fill(Color(nsColor: .controlBackgroundColor).opacity(0.6))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.07)))
    }

    private func cardHeading(_ title: String, subtitle: String, icon: String, number: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.tint).frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(number).font(.system(.caption, design: .monospaced)).foregroundStyle(.tertiary)
        }
    }

    private func metric(_ title: String, _ value: String) -> some View {
        HStack { Text(title).foregroundStyle(.secondary); Spacer(); Text(value).monospacedDigit() }.font(.caption)
    }

    private var destinationRatio: Double {
        (state.selectedDisplay?.aspectRatio ?? 16/10) * state.configuration.outputArea.width/state.configuration.outputArea.height
    }
    private var inputRatio: Double { destinationRatio/state.deviceAspectRatio }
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
            if isInput && state.configuration.lockAspectRatio {
                if key == 0 { changed.height = changed.width/inputRatio } else { changed.width = changed.height*inputRatio }
                let scale = min(1, min(1/changed.width, 1/changed.height))
                changed.width *= scale; changed.height *= scale
            }
            changed.x = area.center.x-changed.width/2; changed.y = area.center.y-changed.height/2
        }
        if isInput { state.setInput(changed.bounded()) } else { state.setOutput(changed.bounded()) }
    }
}
