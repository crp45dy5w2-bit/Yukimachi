import AVFoundation

/// タイプライター風の音をその場で合成して鳴らす。音声ファイルは使わない。
///
/// - 普通のキー: 「カタッ」… 金属の打鍵音 + 低い「コッ」という胴鳴り + 活字が戻る小さな音
/// - 改行:       「チーン」(ベル) → 「カリッ」(行送り) → 「ジャーッ」(キャリッジが戻る) → 「ガシャン」(止まる)
/// - 削除:       低くて控えめな「コトッ」
final class KeySound {
    static let shared = KeySound()

    enum Kind { case normal, newline, delete }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var sr: Double { format.sampleRate }

    /// 打鍵用（重なってもいいように何台か用意して順番に使う）
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    /// 改行は長い音なので、打鍵に上書きされないよう専用にする
    private let returnPlayer = AVAudioPlayerNode()

    private var strikes: [AVAudioPCMBuffer] = []
    private var deletes: [AVAudioPCMBuffer] = []
    private var carriageReturn: AVAudioPCMBuffer!

    private init() {
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.attach(returnPlayer)
        engine.connect(returnPlayer, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.45
        // タイピング音は控えめに（前の半分）
        players.forEach { $0.volume = Self.typingVolume }
        returnPlayer.volume = Self.typingVolume

        // 毎回まったく同じ音だと機械っぽいので、少しずつ違う音を何種類か作っておく
        strikes = (0..<8).map { _ in buffer(from: makeStrike(low: false)) }
        deletes = (0..<4).map { _ in buffer(from: makeStrike(low: true)) }
        carriageReturn = buffer(from: makeCarriageReturn())

        start()
    }

    private func start() {
        do {
            try engine.start()
            players.forEach { $0.play() }
            returnPlayer.play()
        } catch {
            NSLog("Yukimachi: audio start failed: \(error)")
        }
    }

    /// 右下のスピーカーボタンで切り替える。アプリを閉じても覚えておく。
    static let mutedKey = "muted"
    static let typingVolume: Float = 0.5

    func play(_ kind: Kind) {
        if UserDefaults.standard.bool(forKey: Self.mutedKey) { return }
        if !engine.isRunning { start() }
        switch kind {
        case .newline:
            if !returnPlayer.isPlaying { returnPlayer.play() }
            returnPlayer.scheduleBuffer(carriageReturn, at: nil, options: .interrupts)
        case .normal, .delete:
            let buf = (kind == .normal ? strikes : deletes).randomElement()!
            let p = players[nextPlayer]
            nextPlayer = (nextPlayer + 1) % players.count
            if !p.isPlaying { p.play() }
            p.scheduleBuffer(buf, at: nil, options: .interrupts)
        }
    }

    // MARK: - 音づくり

    /// 打鍵音。low = true で削除用の低く控えめな音。
    func makeStrike(low: Bool) -> [Float] {
        let n = Int(sr * 0.13)
        var out = [Float](repeating: 0, count: n)

        var click = Biquad.bandpass(f: low ? .random(in: 1300...1700) : .random(in: 1900...2700), q: 1.1, sr: sr)
        var body = Biquad.bandpass(f: low ? .random(in: 420...560) : .random(in: 650...950), q: 2.8, sr: sr)
        var release = Biquad.bandpass(f: .random(in: 2800...3600), q: 1.5, sr: sr)
        let thunkF = low ? Double.random(in: 75...95) : Double.random(in: 105...145)
        let releaseAt = Double.random(in: 0.038...0.055)
        var phase = 0.0

        for i in 0..<n {
            let t = Double(i) / sr
            let w = Double.random(in: -1...1)
            // 活字が紙に当たる「カッ」
            var s = click.process(w * exp(-t * 380)) * 1.0
            // 本体が鳴る「タ」
            s += body.process(w * exp(-t * 75)) * 0.9
            // 低い「コッ」（音程が少し下がりながら消える）
            phase += 2 * .pi * thunkF * (1 + 0.7 * exp(-t * 90)) / sr
            s += sin(phase) * exp(-t * 48) * min(1, t / 0.0008) * 0.55
            // 活字が戻る小さな「チッ」
            let rt = t - releaseAt
            s += release.process(rt > 0 ? w * exp(-rt * 600) : 0) * 0.25
            out[i] = Float(s)
        }
        return normalized(out, peak: low ? 0.45 : 0.7)
    }

    /// 改行音：ベル → 行送り → キャリッジが戻る音 → 止まる音
    func makeCarriageReturn() -> [Float] {
        let n = Int(sr * 1.0)
        var out = [Float](repeating: 0, count: n)

        var ratchet = Biquad.bandpass(f: 2300, q: 1.4, sr: sr)
        var slide = Biquad.bandpass(f: 1500, q: 0.9, sr: sr)
        var slideLow = Biquad.bandpass(f: 380, q: 1.2, sr: sr)
        var stopBody = Biquad.bandpass(f: 600, q: 2.0, sr: sr)
        var stopClick = Biquad.bandpass(f: 1800, q: 1.0, sr: sr)

        // ベルの倍音（鐘らしく、整数倍からずらす）
        let bellF = 1046.5 // C6：前より低め
        let partials: [(ratio: Double, amp: Double, decay: Double)] = [
            (1.0, 1.0, 5.5), (2.0, 0.3, 8), (2.76, 0.22, 11), (5.4, 0.06, 18),
        ]
        let feeds = [0.11, 0.155]        // 行送りの「カリッ」2回
        let slideStart = 0.17, slideEnd = 0.50
        let stopAt = 0.50

        for i in 0..<n {
            let t = Double(i) / sr
            let w = Double.random(in: -1...1)
            var s = 0.0

            // チーン
            for p in partials {
                s += sin(2 * .pi * bellF * p.ratio * t) * p.amp * exp(-t * p.decay)
            }
            s *= 0.32 * min(1, t / 0.001)

            // カリッ
            var feedIn = 0.0
            for f in feeds where t > f { feedIn += w * exp(-(t - f) * 420) }
            s += ratchet.process(feedIn) * 0.8

            // ジャーッ（ラチェットが細かく刻む音。だんだん速くなる）
            var slideIn = 0.0
            if t > slideStart && t < slideEnd + 0.03 {
                let u = (t - slideStart) / (slideEnd - slideStart)          // 0→1
                let env = sin(.pi * min(1, u)) * (t > slideEnd ? exp(-(t - slideEnd) * 120) : 1)
                let rate = 45 + 40 * u                                     // 刻みの速さ
                let tick = pow(0.5 + 0.5 * sin(2 * .pi * rate * (t - slideStart) * (1 + u * 0.5)), 6)
                slideIn = w * env * (0.35 + 0.65 * tick)
            }
            s += slide.process(slideIn) * 0.55 + slideLow.process(slideIn) * 0.35

            // ガシャン
            let st = t - stopAt
            if st > 0 {
                s += stopClick.process(w * exp(-st * 260)) * 0.9
                s += stopBody.process(w * exp(-st * 40)) * 0.8
                s += sin(2 * .pi * 85 * st * (1 + 0.5 * exp(-st * 60))) * exp(-st * 30) * 0.6
            } else {
                _ = stopClick.process(0); _ = stopBody.process(0)
            }

            out[i] = Float(s)
        }
        return normalized(out, peak: 0.75)
    }

    // MARK: - 補助

    private func normalized(_ x: [Float], peak: Float) -> [Float] {
        let m = x.map { abs($0) }.max() ?? 1
        guard m > 0 else { return x }
        // 最後の数ミリでふわっと消して、ブツッというノイズを防ぐ
        let fade = Int(sr * 0.004)
        return x.enumerated().map { i, v in
            let tail = min(1, Float(x.count - i) / Float(fade))
            return v / m * peak * tail
        }
    }

    private func buffer(from samples: [Float]) -> AVAudioPCMBuffer {
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count))!
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count)
        }
        return b
    }
}

/// 特定の高さの音だけを通すフィルタ（バンドパス）。
struct Biquad {
    private var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
    private var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0

    static func bandpass(f: Double, q: Double, sr: Double) -> Biquad {
        let w0 = 2 * Double.pi * f / sr
        let alpha = sin(w0) / (2 * q)
        let a0 = 1 + alpha
        var bq = Biquad()
        bq.b0 = alpha / a0
        bq.b1 = 0
        bq.b2 = -alpha / a0
        bq.a1 = -2 * cos(w0) / a0
        bq.a2 = (1 - alpha) / a0
        return bq
    }

    mutating func process(_ x: Double) -> Double {
        let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2 = x1; x1 = x
        y2 = y1; y1 = y
        return y
    }
}
