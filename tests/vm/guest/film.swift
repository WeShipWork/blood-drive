// Looks at what a recording holds, with the parts of macOS that play videos and read text in pictures.
//   film video FILE FOLDER [FROM TO]    the length, the size and nine frames, as JSON; each frame goes to FOLDER as a bitmap. With two
//                             times in seconds, the frames lie between them, ten in each second
//   film text FILE...         the text that macOS reads in each picture, as JSON
import AVFoundation
import ImageIO
import Vision

func say(_ thing: Any) { print(String(decoding: try! JSONSerialization.data(withJSONObject: thing, options: [.sortedKeys]), as: UTF8.self)) }

let words = CommandLine.arguments
if words[1] == "text" {
    var out: [String: [String]] = [:]
    for path in words.dropFirst(2) {
        let ask = VNRecognizeTextRequest()
        ask.recognitionLevel = .accurate
        ask.usesLanguageCorrection = false
        try! VNImageRequestHandler(url: URL(fileURLWithPath: path)).perform([ask])
        out[path] = (ask.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    }
    say(out)
} else {
    let film = AVURLAsset(url: URL(fileURLWithPath: words[2])), folder = URL(fileURLWithPath: words[3])
    let seconds = CMTimeGetSeconds(film.duration)
    guard let track = film.tracks(withMediaType: .video).first, seconds > 0 else { say(["playable": film.isPlayable, "seconds": 0]); exit(0) }
    let maker = AVAssetImageGenerator(asset: film)
    maker.requestedTimeToleranceBefore = .zero
    maker.requestedTimeToleranceAfter = .zero
    var frames: [[String: Any]] = []
    let part = words.count > 5 ? (from: Double(words[4])!, to: Double(words[5])!) : (from: 0, to: seconds)
    let steps = words.count > 5 ? Int((part.to - part.from) * 10) : 8
    for step in 0...steps {
        let time = max(0, min(part.from + (part.to - part.from) * Double(step) / Double(steps), seconds - 0.04))
        guard let image = try? maker.copyCGImage(at: CMTime(seconds: time, preferredTimescale: 6000), actualTime: nil) else { continue }
        let place = folder.appendingPathComponent("frame-\(step).bmp")
        let file = CGImageDestinationCreateWithURL(place as CFURL, "com.microsoft.bmp" as CFString, 1, nil)!
        CGImageDestinationAddImage(file, image, nil)
        CGImageDestinationFinalize(file)
        frames.append(["at": time, "file": place.path])
    }
    say(["playable": film.isPlayable, "seconds": seconds, "width": track.naturalSize.width, "height": track.naturalSize.height, "sound": film.tracks(withMediaType: .audio).count, "frames": frames])
}
