import AppKit
import AudioToolbox
import CoreAudio
import Foundation
import MusicKit
import SwiftUI
import WebKit

struct TrackItem: Codable {
    let id: String
    let title: String
    let artist: String
    let seconds: Double
}

struct Command: Decodable {
    let cmd: String
    let side: String?
    let gap: Double?
    let run: Int?
    let meter: Bool?
    let on: Bool?
    let text: String?
    let tracks: [TrackItem]?
}

struct DeckError: Error {
    let code: String
    let message: String
}

/// Measures the loudness of what the Mac is playing. No audio is stored or passed on.
@available(macOS 14.2, *)
final class LevelTap: @unchecked Sendable {
    private let queue = DispatchQueue(label: "local.tapebuddy.level", qos: .userInitiated)
    private let onLevel: @Sendable (Float, Float) -> Void
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    // Only touched on `queue`.
    private var sumL: Float = 0
    private var sumR: Float = 0
    private var frames = 0
    private var lastSent = DispatchTime.now()

    init(onLevel: @escaping @Sendable (Float, Float) -> Void) { self.onLevel = onLevel }

    func start() -> OSStatus {
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.name = "Tape Buddy"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        var err = AudioHardwareCreateProcessTap(description, &tapID)
        guard err == noErr else { return err }

        // The device holds only the tap, so the real output device is left alone.
        let device: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Tape Buddy Level",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[String: Any]](),
            kAudioAggregateDeviceTapListKey: [
                [
                    kAudioSubTapUIDKey: description.uuid.uuidString,
                    kAudioSubTapDriftCompensationKey: true,
                ] as [String: Any]
            ],
        ]
        err = AudioHardwareCreateAggregateDevice(device as CFDictionary, &deviceID)
        guard err == noErr else { stop(); return err }

        err = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, queue) { [weak self] _, input, _, _, _ in
            self?.measure(input)
        }
        guard err == noErr else { stop(); return err }
        err = AudioDeviceStart(deviceID, procID)
        if err != noErr { stop() }
        return err
    }

    func stop() {
        if deviceID != AudioObjectID(kAudioObjectUnknown) {
            if let procID {
                _ = AudioDeviceStop(deviceID, procID)
                _ = AudioDeviceDestroyIOProcID(deviceID, procID)
            }
            procID = nil
            _ = AudioHardwareDestroyAggregateDevice(deviceID)
            deviceID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != AudioObjectID(kAudioObjectUnknown) {
            _ = AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }

    private func measure(_ input: UnsafePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = buffers.first, let left = first.mData?.assumingMemoryBound(to: Float.self) else { return }
        let channels = max(1, Int(first.mNumberChannels))
        let count = Int(first.mDataByteSize) / MemoryLayout<Float>.size / channels
        // Either one interleaved stereo buffer or one buffer per channel.
        var right = channels > 1 ? left + 1 : left
        if channels == 1, buffers.count > 1, buffers[1].mDataByteSize >= first.mDataByteSize,
           let second = buffers[1].mData?.assumingMemoryBound(to: Float.self) {
            right = second
        }
        for i in 0..<count {
            let l = left[i * channels]
            let r = right[i * channels]
            sumL += l * l
            sumR += r * r
        }
        frames += count
        let now = DispatchTime.now()
        guard frames > 0, now.uptimeNanoseconds - lastSent.uptimeNanoseconds > 40_000_000 else { return }
        onLevel((sumL / Float(frames)).squareRoot(), (sumR / Float(frames)).squareRoot())
        sumL = 0
        sumR = 0
        frames = 0
        lastSent = now
    }
}

/// Starts and stops the level tap away from the main thread.
@MainActor
final class Meter {
    var send: @MainActor (Float, Float) -> Void = { _, _ in }
    private let control = DispatchQueue(label: "local.tapebuddy.meter")
    private var tap: AnyObject?
    private var idleStop: Task<Void, Never>?

    /// `temporary` is used only to let macOS ask for permission.
    func start(temporary: Bool) {
        idleStop?.cancel()
        if temporary {
            idleStop = Task { [weak self] in
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled { self?.stop() }
            }
        }
        guard tap == nil else { return }
        if #available(macOS 14.2, *) {
            let new = LevelTap { [weak self] l, r in
                Task { @MainActor in self?.send(l, r) }
            }
            tap = new
            control.async {
                let err = new.start()
                if err != noErr { NSLog("Tape Buddy: level tap failed (%d)", err) }
            }
        }
    }

    func stop() {
        idleStop?.cancel()
        if #available(macOS 14.2, *), let old = tap as? LevelTap {
            control.async { old.stop() }
        }
        tap = nil
    }
}

/// Plays one tape side track by track, with real gaps in between.
@MainActor
final class Deck {
    var send: ([String: Any]) -> Void = { _ in }
    private let player = ApplicationMusicPlayer.shared
    let meter = Meter()
    private var task: Task<Void, Never>?
    private var run = 0

    func start(_ tracks: [TrackItem], gap: Double, side: String, run: Int, metered: Bool) {
        let previous = task
        previous?.cancel()
        task = Task { [weak self] in
            await previous?.value
            self?.run = run
            await self?.record(tracks, gap: gap, side: side, metered: metered)
        }
    }

    func stop() {
        task?.cancel()
        player.stop()
    }

    private func report(_ message: [String: Any]) {
        send(message.merging(["run": run]) { a, _ in a })
    }

    private func record(_ tracks: [TrackItem], gap: Double, side: String, metered: Bool) async {
        // The Mac must not fall asleep while the tape is running.
        let awake = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled], reason: "Tape Buddy")
        defer {
            ProcessInfo.processInfo.endActivity(awake)
            meter.stop()
        }
        if metered { meter.start(temporary: false) } else { meter.stop() }
        do {
            guard await MusicAuthorization.request() == .authorized else {
                throw DeckError(code: "auth", message: "")
            }
            if let sub = try? await MusicSubscription.current, !sub.canPlayCatalogContent {
                throw DeckError(code: "sub", message: "")
            }
            let songs = try tracks.map { try makeSong($0) }
            for left in stride(from: 5, to: 0, by: -1) {
                report(["state": "countdown", "left": left])
                try await Task.sleep(for: .seconds(1))
            }
            for (i, track) in tracks.enumerated() {
                try await play(songs[i], track, index: i, total: tracks.count, side: side)
                if i < tracks.count - 1 {
                    report(["state": "gap"])
                    // Detecting the end and starting the next track already takes about half a second.
                    try await Task.sleep(for: .seconds(max(0, gap - 0.5)))
                }
            }
            player.stop()
            report(["state": "done", "side": side])
        } catch let e as DeckError {
            player.stop()
            report(["state": "error", "code": e.code, "message": e.message])
        } catch {
            player.stop()
            if Task.isCancelled || error is CancellationError {
                report(["state": "stopped"])
            } else {
                let e = error as NSError
                report(["state": "error", "code": "start",
                      "message": "\(error.localizedDescription) (\(e.domain) \(e.code))"])
            }
        }
    }

    private func play(_ song: Song, _ track: TrackItem, index: Int, total: Int, side: String) async throws {
        player.queue = ApplicationMusicPlayer.Queue(for: [song])
        player.state.repeatMode = MusicPlayer.RepeatMode.none
        player.state.shuffleMode = MusicPlayer.ShuffleMode.off
        try await player.prepareToPlay()
        try Task.checkCancellation()
        try await player.play()

        var started = false
        var last = 0.0
        var waiting = 0.0
        let step = 0.2
        while true {
            try await Task.sleep(for: .milliseconds(200))
            let raw = player.playbackTime
            let time = raw.isFinite ? raw : 0
            let isPlaying = player.state.playbackStatus == .playing
            let nearEnd = last >= track.seconds - 4

            if started && nearEnd && (!isPlaying || time < last - 5 || time > track.seconds + 4) { return }
            if isPlaying && time > 0 {
                started = true
                waiting = 0
                last = max(last, time)
                report(["state": "playing", "side": side, "index": index, "total": total,
                      "title": track.artist.isEmpty ? track.title : "\(track.artist) - \(track.title)",
                      "time": time, "duration": max(1, track.seconds)])
            } else {
                waiting += step
                if !started && waiting > 20 { throw DeckError(code: "start", message: track.title) }
                if started && waiting > 8 { throw DeckError(code: "break", message: track.title) }
            }
        }
    }

    private func makeSong(_ t: TrackItem) throws -> Song {
        let params: [String: Any] = ["id": t.id, "kind": "song"]
        let attributes: [String: Any] = [
            "name": t.title,
            "artistName": t.artist,
            "albumName": "",
            "durationInMillis": Int(t.seconds * 1000),
            "playParams": params,
        ]
        let json: [String: Any] = ["id": t.id, "type": "songs", "attributes": attributes]
        return try JSONDecoder().decode(Song.self, from: JSONSerialization.data(withJSONObject: json))
    }
}

/// Keeps tapes and templates in a file, so they survive a cleared web cache.
enum Store {
    private static var file: URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = base.appendingPathComponent("Tape Buddy", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("tapes.json")
    }

    static func write(_ text: String) {
        guard let file, isValid(Data(text.utf8)) else { return }
        do { try Data(text.utf8).write(to: file, options: .atomic) } catch {
            NSLog("Tape Buddy: saving failed: %@", error.localizedDescription)
        }
    }

    /// Script that hands the saved data to the page before it starts.
    static func script() -> String? {
        guard let file, let data = try? Data(contentsOf: file), isValid(data),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return "window.tbStored = \(text);"
    }

    private static func isValid(_ data: Data) -> Bool {
        (try? JSONSerialization.jsonObject(with: data)) is [String: Any]
    }
}

@MainActor
final class Bridge: NSObject, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
    let deck = Deck()
    weak var web: WKWebView?

    func attach(_ view: WKWebView) {
        web = view
        deck.send = { [weak self] message in
            guard let data = try? JSONSerialization.data(withJSONObject: message),
                  let json = String(data: data, encoding: .utf8) else { return }
            self?.web?.evaluateJavaScript("window.tbNative(\(json))", completionHandler: nil)
        }
        deck.meter.send = { [weak self] l, r in
            guard l.isFinite, r.isFinite else { return }
            self?.web?.evaluateJavaScript("window.tbLevel(\(l),\(r))", completionHandler: nil)
        }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let text = message.body as? String,
              let command = try? JSONDecoder().decode(Command.self, from: Data(text.utf8)) else { return }
        switch command.cmd {
        case "play": deck.start(command.tracks ?? [], gap: command.gap ?? 2, side: command.side ?? "A",
                                run: command.run ?? 0, metered: command.meter ?? false)
        case "stop": deck.stop()
        case "meter":
            if command.on == true { deck.meter.start(temporary: true) } else { deck.meter.stop() }
        case "store":
            if let text = command.text { Store.write(text) }
        case "print": printPage()
        default: break
        }
    }

    private func printPage() {
        guard let web, let window = web.window else { return }
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.topMargin = 34
        info.bottomMargin = 34
        info.leftMargin = 34
        info.rightMargin = 34
        info.scalingFactor = 1
        let job = web.printOperation(with: info)
        job.view?.frame = web.bounds
        job.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
    }

    @objc(webView:runOpenPanelWithParameters:initiatedByFrame:completionHandler:)
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = false
        completionHandler(panel.runModal() == .OK ? panel.urls : nil)
    }

    @objc(webView:runJavaScriptConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) {
        let alert = NSAlert()
        alert.messageText = message
        alert.addButton(withTitle: "OK")
        alert.addButton(withTitle: "Abbrechen")
        completionHandler(alert.runModal() == .alertFirstButtonReturn)
    }

    // Only the bundled page may load in this window.
    @objc(webView:decidePolicyForNavigationAction:decisionHandler:)
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        let url = navigationAction.request.url
        if url?.isFileURL == true { return decisionHandler(.allow) }
        decisionHandler(.cancel)
        // Links to a track open in the Music app.
        if navigationAction.navigationType == .linkActivated, let url, url.scheme == "music",
           ["music.apple.com", "itunes.apple.com"].contains(url.host ?? "") {
            NSWorkspace.shared.open(url)
        }
    }
}

struct WebPage: NSViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "tapebuddy")
        if let saved = Store.script() {
            config.userContentController.addUserScript(
                WKUserScript(source: saved, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        let view = WKWebView(frame: .zero, configuration: config)
        view.uiDelegate = context.coordinator
        view.navigationDelegate = context.coordinator
        context.coordinator.attach(view)
        if let page = Bundle.main.url(forResource: "tape-buddy", withExtension: "html") {
            view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct TapeBuddyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Window("Tape Buddy", id: "main") {
            WebPage()
                .frame(minWidth: 720, minHeight: 600)
                .preferredColorScheme(.light)
        }
        .defaultSize(width: 1000, height: 900)
    }
}
