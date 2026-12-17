import SwiftUI

enum FontSize {
    static let key = "fontSize"
    static let `default`: Double = 21
    static let range: ClosedRange<Double> = 12...48
    static let step: Double = 2

    static func bigger(_ s: Double) -> Double { min(range.upperBound, s + step) }
    static func smaller(_ s: Double) -> Double { max(range.lowerBound, s - step) }
}

@main
struct YukimachiApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = DocumentStore()
    @AppStorage(FontSize.key) private var fontSize = FontSize.default

    var body: some Scene {
        WindowGroup {
            EditorScreen(store: store)
                .frame(minWidth: 800, minHeight: 500)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1100, height: 720)
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button("保存") { store.save() }
                    .keyboardShortcut("s")
                Button("別名で保存…") { store.saveAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            CommandGroup(after: .textFormatting) {
                Button("文字を大きく") { fontSize = FontSize.bigger(fontSize) }
                    .keyboardShortcut("+")
                Button("文字を小さく") { fontSize = FontSize.smaller(fontSize) }
                    .keyboardShortcut("-")
                Button("文字の大きさを元に戻す") { fontSize = FontSize.default }
                    .keyboardShortcut("0")
                Divider()
                Button("入力する範囲を元に戻す") {
                    NotificationCenter.default.post(name: TextArea.resetNotification, object: nil)
                }
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

/// 画面全体のレイアウト：白い背景、下に町並み、中央に文章、その上に雪、右下に文字サイズのボタン。
struct EditorScreen: View {
    @ObservedObject var store: DocumentStore
    @AppStorage(FontSize.key) private var fontSize = FontSize.default
    @StateObject private var area = TextArea()
    @State private var dragOrigin: TextArea.Edges?
    @State private var adjusting = false
    @AppStorage("weather") private var weather: Weather = .snow
    @AppStorage("autoFall") private var autoFall = false
    @AppStorage(KeySound.mutedKey) private var muted = false
    @AppStorage("night") private var night = false
    private let snow = SnowField()

    private func updateAmbience() {
        Ambience.shared.update(rain: weather == .rain, muted: muted)
    }

    /// 角をドラッグしたときに範囲を動かす
    private func cornerDrag(_ corner: UnitPoint, size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { v in
                if dragOrigin == nil { dragOrigin = area.edges }
                adjusting = true
                area.move(corner, from: dragOrigin!, by: v.translation, in: size)
            }
            .onEnded { _ in
                dragOrigin = nil
                adjusting = false
            }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // 空：昼は白、夜は紺。切り替えるとゆっくり移り変わる
            Color.white
            LinearGradient(colors: [Palette.nightSkyTop, Palette.nightSkyBottom],
                           startPoint: .top, endPoint: .bottom)
                .opacity(night ? 1 : 0)

            CityscapeView(night: false)
                .opacity(night ? 0 : 1)
            CityscapeView(night: true)
                .opacity(night ? 1 : 0)

            GeometryReader { geo in
                let rect = area.rect(in: geo.size)
                WritingView(text: $store.text, fontSize: CGFloat(fontSize), night: night) { key in
                    switch key {
                    case .character:
                        snow.keyBurst(newline: false)
                        KeySound.shared.play(.normal)
                    case .newline:
                        snow.keyBurst(newline: true)
                        KeySound.shared.play(.newline)
                    case .delete:
                        KeySound.shared.play(.delete)
                    }
                }
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)

                // ドラッグ中だけ、範囲を点線で見せる
                if adjusting {
                    Rectangle()
                        .strokeBorder(Palette(night: night).outline, style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                        .allowsHitTesting(false)
                }
            }

            SnowView(field: snow, weather: weather, autoFall: autoFall, night: night)
                .allowsHitTesting(false)

            // 左上の「 と 右下の 」
            GeometryReader { geo in
                let rect = area.rect(in: geo.size)
                CornerHandle(glyph: "「", help: "ドラッグして入力する範囲を変える")
                    .position(x: rect.minX - 16, y: rect.minY - 10)
                    .gesture(cornerDrag(.topLeading, size: geo.size))
                CornerHandle(glyph: "」", help: "ドラッグして入力する範囲を変える")
                    .position(x: rect.maxX + 16, y: rect.maxY + 10)
                    .gesture(cornerDrag(.bottomTrailing, size: geo.size))
            }

            HStack(spacing: 14) {
                if let toast = store.toast {
                    Text(toast)
                        .font(.system(size: 12))
                        .foregroundStyle(Palette(night: night).icon)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Palette(night: night).panel, in: Capsule())
                        .transition(.opacity)
                }
                WeatherControls(weather: $weather, autoFall: $autoFall)
                DayNightToggle(night: $night)
                SoundToggle()
                FontSizeControls(size: $fontSize)
            }
            .padding(28)
            .animation(.easeInOut(duration: 0.25), value: store.toast)
        }
        .environment(\.night, night)
        .animation(.easeInOut(duration: 1.2), value: night)
        .ignoresSafeArea()
        .onAppear { updateAmbience() }
        .onChange(of: weather) { updateAmbience() }
        .onChange(of: muted) { updateAmbience() }
        .background(WindowSetup())
    }
}

/// 入力する範囲。画面の大きさに対する割合（0〜1）で覚えておくので、
/// 全画面でもウィンドウでも同じ見た目の位置になる。アプリを閉じても覚えている。
final class TextArea: ObservableObject {
    struct Edges: Equatable {
        var left: Double, top: Double, right: Double, bottom: Double
    }

    static let defaultEdges = Edges(left: 0.30, top: 0.07, right: 0.70, bottom: 0.78)
    static let resetNotification = Notification.Name("YukimachiResetTextArea")
    private static let key = "textArea"

    /// いちばん小さくできる大きさ（ポイント）
    private let minWidth: CGFloat = 220
    private let minHeight: CGFloat = 120

    @Published var edges: Edges {
        didSet {
            UserDefaults.standard.set([edges.left, edges.top, edges.right, edges.bottom], forKey: Self.key)
        }
    }

    init() {
        if let a = UserDefaults.standard.array(forKey: Self.key) as? [Double], a.count == 4 {
            edges = Edges(left: a[0], top: a[1], right: a[2], bottom: a[3])
        } else {
            edges = Self.defaultEdges
        }
        NotificationCenter.default.addObserver(forName: Self.resetNotification, object: nil, queue: .main) { [weak self] _ in
            self?.edges = Self.defaultEdges
        }
    }

    func rect(in size: CGSize) -> CGRect {
        CGRect(x: edges.left * size.width, y: edges.top * size.height,
               width: (edges.right - edges.left) * size.width,
               height: (edges.bottom - edges.top) * size.height)
    }

    func move(_ corner: UnitPoint, from start: Edges, by d: CGSize, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        let dx = d.width / size.width, dy = d.height / size.height
        let minW = minWidth / size.width, minH = minHeight / size.height
        let margin = 0.015   // 角の記号が画面の外に出ないように
        var e = start
        if corner == .topLeading {
            e.left = min(max(start.left + dx, margin), start.right - minW)
            e.top = min(max(start.top + dy, margin), start.bottom - minH)
        } else {
            e.right = max(min(start.right + dx, 1 - margin), start.left + minW)
            e.bottom = max(min(start.bottom + dy, 1 - margin), start.top + minH)
        }
        edges = e
    }
}

/// 角の「 」。触れると手のカーソルになる。
struct CornerHandle: View {
    let glyph: String
    let help: String
    @State private var hovering = false
    @Environment(\.night) private var night

    var body: some View {
        Text(glyph)
            .font(.custom("HiraMinProN-W3", size: 26))
            .foregroundStyle(hovering ? Palette(night: night).handleHover : Palette(night: night).handle)
            .frame(width: 40, height: 40)
            .contentShape(Rectangle())
            .onHover { inside in
                hovering = inside
                if inside { NSCursor.openHand.push() } else { NSCursor.pop() }
            }
            .help(help)
            .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// 「❄︎ ☂︎ | 自動」：雪と雨の切り替えと、自動で降らせるボタン
struct WeatherControls: View {
    @Binding var weather: Weather
    @Binding var autoFall: Bool
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    var body: some View {
        HStack(spacing: 2) {
            choice(.snow, symbol: "snowflake", help: "雪にする")
            choice(.rain, symbol: "cloud.rain", help: "雨にする")

            Rectangle()
                .fill(p.divider)
                .frame(width: 1, height: 16)
                .padding(.horizontal, 4)

            Button {
                autoFall.toggle()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: autoFall ? "play.fill" : "play")
                        .font(.system(size: 10, weight: .semibold))
                    Text("自動")
                        .font(.system(size: 12, weight: .medium))
                }
                .foregroundStyle(autoFall ? p.iconStrong : p.icon)
                .padding(.horizontal, 9)
                .frame(height: 28)
                .background(autoFall ? p.selectedFill : .clear, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .help(autoFall ? "自動で降らせるのをやめる" : "打たなくても自動で降らせる")
        }
        .padding(4)
        .background(p.panel, in: Capsule())
        .overlay(Capsule().stroke(p.panelStroke))
        .animation(.easeOut(duration: 0.15), value: weather)
        .animation(.easeOut(duration: 0.15), value: autoFall)
    }

    private func choice(_ w: Weather, symbol: String, help: String) -> some View {
        let selected = weather == w
        return Button {
            weather = w
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(selected ? p.iconStrong : p.iconWeak)
                .frame(width: 30, height: 28)
                .background(selected ? p.selectedFill : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
    }
}

/// 右下のスピーカー。押すと音が消える／戻る。
struct SoundToggle: View {
    @AppStorage(KeySound.mutedKey) private var muted = false
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    var body: some View {
        Button {
            muted.toggle()
        } label: {
            Image(systemName: muted ? "speaker.slash" : "speaker.wave.2")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(muted ? p.iconWeak : p.icon)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(muted ? "音を出す" : "音を消す")
        .padding(4)
        .background(p.panel, in: Circle())
        .overlay(Circle().stroke(p.panelStroke))
    }
}

/// 右下の「−  21  ＋」
struct FontSizeControls: View {
    @Binding var size: Double
    @Environment(\.night) private var night
    private var p: Palette { Palette(night: night) }

    var body: some View {
        HStack(spacing: 4) {
            button("minus", help: "文字を小さく (⌘−)") { size = FontSize.smaller(size) }
                .disabled(size <= FontSize.range.lowerBound)
            Text("\(Int(size))")
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundStyle(p.icon)
                .monospacedDigit()
                .frame(width: 24)
            button("plus", help: "文字を大きく (⌘＋)") { size = FontSize.bigger(size) }
                .disabled(size >= FontSize.range.upperBound)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(p.panel, in: Capsule())
        .overlay(Capsule().stroke(p.panelStroke))
    }

    private func button(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(p.icon)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(help)
    }
}

/// 昼と夜の切り替え（☀︎ / ☾）
struct DayNightToggle: View {
    @Binding var night: Bool
    private var p: Palette { Palette(night: night) }

    var body: some View {
        Button {
            night.toggle()
        } label: {
            Image(systemName: night ? "moon.stars" : "sun.max")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(p.icon)
                .frame(width: 28, height: 28)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .help(night ? "昼にする" : "夜にする")
        .padding(4)
        .background(p.panel, in: Circle())
        .overlay(Circle().stroke(p.panelStroke))
    }
}

/// ウィンドウの見た目を整える。全画面は緑のボタンか ⌃⌘F で切り替えられる。
struct WindowSetup: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { WindowHook() }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class WindowHook: NSView {
        private var done = false
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window, !done else { return }
            done = true
            window.backgroundColor = .white
            window.titlebarAppearsTransparent = true
            window.collectionBehavior.insert(.fullScreenPrimary)
        }
    }
}
