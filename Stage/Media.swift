import AVKit
import MediaPlayer
import SwiftUI

/// The system's video player. `kind=inline` puts it in a page, `full` presents it, `source=stream` plays a stream of
/// Apple's with subtitles and other languages instead of a still picture, `at` is where it starts, in seconds, and
/// `paused` leaves its controls on the screen.
struct PlayerScene: View {
    let spec: Spec

    var body: some View {
        if spec["kind"] == "full" {
            ZStack {
                Backdrop(spec.background)
                PlayerPresenter(spec: spec)
            }
        } else {
            ZStack {
                Backdrop(spec.background)
                InlinePlayer(spec: spec).frame(width: spec.number("width", 402), height: spec.number("height", 226))
            }
            .ignoresSafeArea()
        }
    }
}

private struct InlinePlayer: UIViewControllerRepresentable {
    let spec: Spec
    func makeUIViewController(context: Context) -> AVPlayerViewController { Media.player(spec) }
    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) { controller.player?.pause() }
}

private struct PlayerPresenter: UIViewControllerRepresentable {
    let spec: Spec

    final class Host: UIViewController {
        var spec = Spec(raw: "")
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            if presentedViewController == nil { present(Media.player(spec), animated: true) }
        }
    }

    func makeUIViewController(context: Context) -> Host {
        let host = Host()
        host.spec = spec
        return host
    }

    func updateUIViewController(_ host: Host, context: Context) {}
    static func dismantleUIViewController(_ host: Host, coordinator: ()) { host.dismiss(animated: false) }
}

@MainActor
enum Media {
    static func player(_ spec: Spec) -> AVPlayerViewController {
        let stream = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8")!
        let player = AVPlayer(url: spec["source"] == "stream" ? stream : still(spec.background))
        player.seek(to: CMTime(seconds: spec.number("at", 0), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
        let controller = AVPlayerViewController()
        controller.player = player
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        if !spec.flag("paused") { player.play() }
        return controller
    }

    /// Two minutes of one picture, so that only the player moves.
    private static func still(_ background: String) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("still.mov")
        try? FileManager.default.removeItem(at: url)
        let renderer = ImageRenderer(content: Backdrop(background).frame(width: 960, height: 540))
        renderer.scale = 2
        let writer = try! AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 1920, AVVideoHeightKey: 1080,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: 1920, kCVPixelBufferHeightKey as String: 1080,
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
        CVPixelBufferLockBaseAddress(buffer!, [])
        CGContext(data: CVPixelBufferGetBaseAddress(buffer!), width: 1920, height: 1080, bitsPerComponent: 8,
                  bytesPerRow: CVPixelBufferGetBytesPerRow(buffer!), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            .draw(renderer.cgImage!, in: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        CVPixelBufferUnlockBaseAddress(buffer!, [])
        for second in 0..<120 {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
            adaptor.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(second), timescale: 1))
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: 120, timescale: 1))
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        return url
    }
}

/// Plays a tone with a title and a cover, for the player of the lock screen. `kind=podcast` skips seconds instead of
/// songs, and `live` has no end.
struct NowPlayingScene: View {
    let spec: Spec
    var body: some View { Backdrop(spec.background).onAppear { NowPlaying.shared.start(spec) } }
}

@MainActor
final class NowPlaying {
    static let shared = NowPlaying()
    private var audio: AVAudioPlayer?

    func start(_ spec: Spec) {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
            audio = try AVAudioPlayer(data: Self.tone(seconds: 217))
        } catch { return NSLog("now playing: \(error)") }
        audio?.numberOfLoops = -1
        audio?.play()
        NSLog("now playing: \(audio?.isPlaying == true)")

        let commands = MPRemoteCommandCenter.shared()
        let podcast = spec["kind"] == "podcast", live = spec["kind"] == "live"
        for command in [commands.playCommand, commands.pauseCommand, commands.togglePlayPauseCommand] {
            command.removeTarget(nil)
            command.addTarget { [weak self] _ in self?.toggle(); return .success }
        }
        for (command, on) in [(commands.nextTrackCommand, !podcast && !live), (commands.previousTrackCommand, !podcast && !live),
                              (commands.skipForwardCommand, podcast), (commands.skipBackwardCommand, podcast),
                              (commands.changePlaybackPositionCommand, !live)] {
            command.removeTarget(nil)
            if on { command.addTarget { _ in .success } }
            command.isEnabled = on
        }
        commands.skipForwardCommand.preferredIntervals = [30]
        commands.skipBackwardCommand.preferredIntervals = [15]

        let size = CGSize(width: 600, height: 600)
        // A cover of four flat colors: what the card takes from it can be told.
        let cover = UIGraphicsImageRenderer(size: size).image { context in
            for (i, color) in [UIColor.systemOrange, .systemPink, .systemIndigo, .systemTeal].enumerated() {
                color.setFill()
                context.fill(CGRect(x: i % 2 * 300, y: i / 2 * 300, width: 300, height: 300))
            }
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: spec["title"] ?? "Solaris", MPMediaItemPropertyArtist: spec["artist"] ?? "Waves",
            MPMediaItemPropertyAlbumTitle: "Album", MPNowPlayingInfoPropertyPlaybackRate: 1.0,
            MPMediaItemPropertyArtwork: MPMediaItemArtwork(boundsSize: size) { _ in cover },
        ]
        if live {
            info[MPNowPlayingInfoPropertyIsLiveStream] = true
        } else {
            info[MPMediaItemPropertyPlaybackDuration] = 217.0
            info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = spec.number("at", 42)
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func toggle() {
        guard let audio else { return }
        if audio.isPlaying { audio.pause() } else { audio.play() }
        MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyPlaybackRate] = audio.isPlaying ? 1.0 : 0.0
    }

    /// A WAV file, too quiet to hear.
    private static func tone(seconds: Int) -> Data {
        let rate = 8000, count = seconds * rate
        var data = Data()
        func put<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); put(UInt32(36 + count * 2)); data.append(contentsOf: Array("WAVEfmt ".utf8))
        put(UInt32(16)); put(UInt16(1)); put(UInt16(1)); put(UInt32(rate)); put(UInt32(rate * 2)); put(UInt16(2)); put(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); put(UInt32(count * 2))
        for i in 0..<count { put(Int16(8 * sin(Double(i) * 0.2))) }
        return data
    }
}
