import AppKit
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
    let tracks: [TrackItem]?
}

struct DeckError: Error {
    let code: String
    let message: String
}

/// Plays one tape side track by track, with real gaps in between.
@MainActor
final class Deck {
    var send: ([String: Any]) -> Void = { _ in }
    private let player = ApplicationMusicPlayer.shared
    private var task: Task<Void, Never>?

    func start(_ tracks: [TrackItem], gap: Double, side: String) {
        let previous = task
        previous?.cancel()
        task = Task { [weak self] in
            await previous?.value
            await self?.run(tracks, gap: gap, side: side)
        }
    }

    func stop() {
        task?.cancel()
        player.stop()
    }

    private func run(_ tracks: [TrackItem], gap: Double, side: String) async {
        // The Mac must not fall asleep while the tape is running.
        let awake = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .idleSystemSleepDisabled], reason: "Tape Buddy")
        defer { ProcessInfo.processInfo.endActivity(awake) }
        do {
            guard await MusicAuthorization.request() == .authorized else {
                throw DeckError(code: "auth", message: "")
            }
            if let sub = try? await MusicSubscription.current, !sub.canPlayCatalogContent {
                throw DeckError(code: "sub", message: "")
            }
            let songs = try tracks.map { try makeSong($0) }
            for left in stride(from: 5, to: 0, by: -1) {
                send(["state": "countdown", "left": left])
                try await Task.sleep(for: .seconds(1))
            }
            for (i, track) in tracks.enumerated() {
                try await play(songs[i], track, index: i, total: tracks.count, side: side)
                if i < tracks.count - 1 {
                    send(["state": "gap"])
                    // Detecting the end and starting the next track already takes about half a second.
                    try await Task.sleep(for: .seconds(max(0, gap - 0.5)))
                }
            }
            player.stop()
            send(["state": "done", "side": side])
        } catch let e as DeckError {
            player.stop()
            send(["state": "error", "code": e.code, "message": e.message])
        } catch {
            player.stop()
            if Task.isCancelled || error is CancellationError {
                send(["state": "stopped"])
            } else {
                let e = error as NSError
                send(["state": "error", "code": "start",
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
                send(["state": "playing", "side": side, "index": index, "total": total,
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
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame,
              let text = message.body as? String,
              let command = try? JSONDecoder().decode(Command.self, from: Data(text.utf8)) else { return }
        switch command.cmd {
        case "play": deck.start(command.tracks ?? [], gap: command.gap ?? 2, side: command.side ?? "A")
        case "stop": deck.stop()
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
        decisionHandler(navigationAction.request.url?.isFileURL == true ? .allow : .cancel)
    }
}

struct WebPage: NSViewRepresentable {
    func makeCoordinator() -> Bridge { Bridge() }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        config.userContentController.add(context.coordinator, name: "tapebuddy")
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
