import SwiftUI
import AppKit
import AVFoundation
import CraCore
/// render shots <dir> | film demo|opening|wink|colour|kick <out.mov> <fps> <from> <to>
@main struct Render {
    @MainActor static func image<V: View>(_ v: V, _ scale: CGFloat, opaque: Bool = true) -> CGImage { let r = ImageRenderer(content: v); r.scale = scale; r.isOpaque = opaque; return r.cgImage! }
    @MainActor static func png(_ i: CGImage, _ p: String) { try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: p)) }
    @MainActor static func flow(_ page: WelcomePage, _ t: Double, _ set: (WelcomeModel, DemoHost) -> Void = { _, _ in }) -> some View {
        let h = DemoHost(), m = WelcomeModel(host: h, page: page); set(m, h)
        return WelcomeFlowView(model: m).environment(\.welcomeFixedTime, t)
    }
    @MainActor static func desk(_ t: Double) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(hex: "#d9c7a8"), Color(hex: "#7d94a8")], startPoint: .top, endPoint: .bottom)
            WelcomeOverlayView(t: t, palette: .cra, window: CGRect(x: 80, y: 50, width: 1280, height: 800), scale: 1)
            if t >= WelcomeOpening.Beat.handOver { flow(.opening, t).clipShape(RoundedRectangle(cornerRadius: 12)).shadow(radius: 20).opacity(WelcomeEase.part(t, WelcomeOpening.Beat.handOver...WelcomeOpening.Beat.handedOver)).offset(x: 80, y: 50) }
        }.frame(width: 1440, height: 900).environment(\.colorScheme, .light)
    }
    @MainActor static func main() async {
        let a = CommandLine.arguments
        if a[1] == "shots" {
            let d = a[2] + "/"
            for (i, t) in [1.0, 2.6, 4.2, 4.5, 5.2, 6.3, 6.8, 7.2, 8.5, 9.0, 9.7, 13].enumerated() { png(image(desk(t), 0.5), d + "op\(String(format: "%02d", i)).png") }
            let theme: (WelcomeModel, DemoHost) -> Void = { m, _ in m.pick(theme: SpaceThemeVariants.theme(key: SpaceColorWheel.adding(to: ["#6FD9A0"], wheel: .analogous, held: nil).0, intensity: 0.55, noise: 0.15, appearance: "auto", wheel: .analogous)) }
            let pages: [(String, WelcomePage, Double, (WelcomeModel, DemoHost) -> Void)] = [
                ("01-abertura", .opening, 13, { _, _ in }), ("02-sem-login", .hello, 11.65, { _, _ in }), ("03-importar", .browser, 14, { _, _ in }),
                ("04-perfis", .browser, 15, { _, h in h.pick(browser: "chrome") }), ("05-apps", .apps, 16, { _, h in h.toggle(app: "open.spotify.com") }),
                ("06-tema", .theme, 17, theme), ("07-anuncios", .privacy, 18, theme), ("08-cartao", .card, 19, theme), ("09-primeiros-passos", .basics, 5, theme)]
            for (n, p, t, s) in pages {
                png(image(flow(p, t, s).environment(\.colorScheme, .light), 2), d + n + ".png")
                if [.hello, .browser, .apps, .theme].contains(p) && n != "04-perfis" { png(image(flow(p, t, s).environment(\.colorScheme, .dark), 1), d + n + "-escuro.png") }
            }
            return
        }
        let kind = a[2], fps = Double(a[4])!, from = Double(a[5])!, to = Double(a[6])!
        let size = kind == "demo" ? CGSize(width: 1920, height: 1190) : ["wink", "colour", "kick"].contains(kind) ? CGSize(width: 1080, height: 1080) : CGSize(width: 1440, height: 900)
        let url = URL(fileURLWithPath: a[3]); try? FileManager.default.removeItem(at: url)
        let w = try! AVAssetWriter(url: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: kind == "demo" ? 5_000_000 : 9_000_000]])
        let ad = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: size.width, kCVPixelBufferHeightKey as String: size.height])
        w.add(input); w.startWriting(); w.startSession(atSourceTime: .zero)
        let n = Int(((to - from) * fps).rounded())
        for f in 0..<n {
            let t = from + Double(f) / fps
            let img: CGImage = autoreleasepool {
                switch kind {
                case "demo": return image(DemoScene(t: t), 1.92)
case "wink": return image(ZStack { Color(hex: "#3139fb"); CraWinkMark(t: t - 0.4, size: 380) }.frame(width: 1080, height: 1080), 1)
                case "kick": return image(ZStack { Color.white; CraKickMark(t: t - 0.4, color: Color(hex: "#3139fb"), size: 380) }.frame(width: 1080, height: 1080), 1)
                case "colour": return image(ZStack { Color.white; CraWinkMark(t: t - 0.4, look: .colour, size: 380) }.frame(width: 1080, height: 1080), 1)
                default: return image(desk(t), 1)
                }
            }
            var pb: CVPixelBuffer?; CVPixelBufferPoolCreatePixelBuffer(nil, ad.pixelBufferPool!, &pb)
            CVPixelBufferLockBaseAddress(pb!, [])
            let c = CGContext(data: CVPixelBufferGetBaseAddress(pb!), width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(pb!), space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)!
            c.draw(img, in: CGRect(origin: .zero, size: size))
            CVPixelBufferUnlockBaseAddress(pb!, [])
            while !input.isReadyForMoreMediaData { try? await Task.sleep(for: .milliseconds(3)) }
            ad.append(pb!, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: CMTimeScale(fps)))
        }
        input.markAsFinished(); await w.finishWriting(); print(kind, from, n, "quadros", w.status == .completed)
    }
}
