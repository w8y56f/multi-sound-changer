import AppKit
import AVFoundation
import CoreAudio
import SwiftUI

struct VolumeFeedback {
    struct Row: Identifiable {
        let id: String
        let name: String
        let level: Double?
    }
    let output: String
    let rows: [Row]
    let message: String?
}

@MainActor
final class VolumeFeedbackWindow {
    static let shared = VolumeFeedbackWindow()
    private var panel: NSPanel?
    private var content: NSHostingView<FeedbackView>?
    private var dismissal: Task<Void, Never>?

    func hide() {
        dismissal?.cancel()
        dismissal = nil
        panel?.orderOut(nil)
    }

    func show(_ feedback: VolumeFeedback) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let screen else { return }

        let view = FeedbackView(feedback: feedback)
        let panel: NSPanel
        let content: NSHostingView<FeedbackView>
        if let existingPanel = self.panel, let existingContent = self.content {
            panel = existingPanel
            content = existingContent
            content.rootView = view
        } else {
            content = NSHostingView(rootView: view)
            panel = makePanel()
            panel.contentView = content
            self.panel = panel
            self.content = content
        }

        let preferences = AppPreferences.shared
        panel.appearance = preferences.appearance.appearance
        place(panel, size: content.fittingSize, on: screen, at: preferences.volumeFeedbackPosition)
        if !panel.isVisible { panel.orderFrontRegardless() }

        dismissal?.cancel()
        dismissal = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(1200))
            } catch {
                return
            }
            self?.hide()
        }
    }

    func reposition(to position: VolumeFeedbackPosition) {
        guard let panel, panel.isVisible, let screen = panel.screen else { return }
        place(panel, size: panel.frame.size, on: screen, at: position)
    }

    private func place(_ panel: NSPanel, size: NSSize, on screen: NSScreen, at position: VolumeFeedbackPosition) {
        let visible = screen.visibleFrame
        let y: CGFloat
        switch position {
        case .center:
            y = visible.midY - size.height / 2
        case .lowerCenter:
            y = visible.minY + visible.height * 0.30 - size.height / 2
        case .bottom:
            y = visible.minY + 60
        }
        let clampedY = max(visible.minY, min(y, visible.maxY - size.height))
        let frame = NSRect(x: visible.midX - size.width / 2, y: clampedY,
                           width: size.width, height: size.height)
        if panel.frame != frame { panel.setFrame(frame, display: true, animate: false) }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        return panel
    }
}

private struct FeedbackView: View {
    @ObservedObject private var preferences = AppPreferences.shared
    @Environment(\.colorScheme) private var colorScheme
    let feedback: VolumeFeedback
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(feedback.output, systemImage: "speaker.wave.2.fill")
                .font(.headline)
                .lineLimit(2)
            ForEach(feedback.rows) { row in
                VStack(spacing: 4) {
                    HStack {
                        Text(row.name).lineLimit(2)
                        Spacer()
                        if let level = row.level {
                            Text(level, format: .percent.precision(.fractionLength(0)))
                                .font(.system(size: 20, weight: .bold, design: .monospaced))
                                .foregroundStyle(.primary)
                                .fixedSize()
                        } else {
                            Text(preferences.text("Unavailable")).foregroundStyle(.secondary)
                        }
                    }.font(.caption)
                    if let level = row.level { volumeBar(level) }
                }
            }
            if let message = feedback.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(width: 340)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private func volumeBar(_ level: Double) -> some View {
        let isDark = colorScheme == .dark
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(Color(white: isDark ? 0.32 : 0.78))
                Rectangle().fill(Color(white: isDark ? 0.96 : 0.19))
                    .frame(width: geometry.size.width * level)
            }
            .clipShape(Capsule())
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }
}

@MainActor
final class VolumeAdjustmentSound {
    static let shared = VolumeAdjustmentSound()

    private var playback: (engine: AVAudioEngine, player: AVAudioPlayerNode, output: AudioDevice, device: AudioDevice)?

    private var idleStop: Task<Void, Never>?

    func stop() {
        idleStop?.cancel()
        idleStop = nil
        playback?.engine.stop()
        playback = nil
    }

    func validate(output: AudioDevice?, members: [AudioDevice]) {
        guard let playback else { return }
        if playback.output != output || !members.contains(playback.device) { stop() }
    }

    private let tone: AVAudioPCMBuffer? = {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800),
              let samples = buffer.floatChannelData?[0] else { return nil }

        buffer.frameLength = buffer.frameCapacity
        for frame in 0..<Int(buffer.frameLength) {
            let time = Double(frame) / format.sampleRate
            let edge = min(time, Double(Int(buffer.frameLength) - 1 - frame) / format.sampleRate)
            let envelope = 0.5 - 0.5 * cos(.pi * min(edge / 0.015, 1))
            samples[frame] = Float(0.12 * envelope * sin(2 * .pi * 660 * time))
        }

        return buffer
    }()

    func play(on device: AudioDevice, through output: AudioDevice, forSpeakerTest: Bool = false) -> Bool {
        guard let tone, !device.isBlackHole, !device.isAggregate else { return false }
        var coldStart = false
        if playback?.device != device || playback?.output != output || playback?.engine.isRunning != true {
            stop()
            guard prepare(device: device, output: output, format: tone.format) else { return false }
            coldStart = true
        }
        guard let playback, let unit = playback.engine.outputNode.audioUnit else { return false }
        var actual = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioUnitGetProperty(unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global,
                                   0, &actual, &size) == noErr, actual == device.id else {
            stop()
            return false
        }

        let player = playback.player
        player.stop()
        player.scheduleBuffer(tone)
        if !forSpeakerTest && coldStart && device.transport == kAudioDeviceTransportTypeUSB {
            // Give an idle USB speaker time to wake before the short tone starts.
            player.play(at: AVAudioTime(hostTime: mach_absolute_time() + AVAudioTime.hostTime(forSeconds: 0.15)))
        } else {
            player.play()
        }
        idleStop?.cancel()
        idleStop = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            self?.stop()
        }
        return true
    }

    private func prepare(device: AudioDevice, output: AudioDevice, format: AVAudioFormat) -> Bool {
        let engine = AVAudioEngine()
        let node = engine.outputNode
        guard let unit = node.audioUnit else { return false }
        let property = kAudioOutputUnitProperty_CurrentDevice
        var deviceID = device.id
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioUnitSetProperty(unit, property, kAudioUnitScope_Global, 0, &deviceID, size) == noErr else { return false }

        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        do {
            try engine.start()
        } catch {
            return false
        }

        playback = (engine, player, output, device)
        return true
    }
}
