import SwiftUI
import AppKit

enum KeyKind {
    case character, newline, delete
}

/// 背景が透けるテキストビュー。キーを押すたびに onKey を呼ぶ。
struct WritingView: NSViewRepresentable {
    @Binding var text: String
    var fontSize: CGFloat
    var night: Bool = false
    var onKey: (KeyKind) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.borderType = .noBorder

        let tv = TypingTextView(frame: .zero)
        tv.minSize = .zero
        tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainerInset = NSSize(width: 0, height: 24)

        tv.drawsBackground = false
        tv.isRichText = false
        tv.allowsUndo = true
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isAutomaticTextReplacementEnabled = false
        tv.isAutomaticSpellingCorrectionEnabled = false
        tv.isContinuousSpellCheckingEnabled = false

        tv.string = text
        Self.applyStyle(size: fontSize, night: night, to: tv)
        context.coordinator.appliedFontSize = fontSize
        context.coordinator.appliedNight = night
        tv.delegate = context.coordinator
        tv.onKey = { kind in context.coordinator.parent.onKey(kind) }

        scroll.documentView = tv
        return scroll
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        let c = context.coordinator
        if c.appliedFontSize != fontSize || c.appliedNight != night,
           let tv = nsView.documentView as? NSTextView, !tv.hasMarkedText() {
            Self.applyStyle(size: fontSize, night: night, to: tv)
            c.appliedFontSize = fontSize
            c.appliedNight = night
        }
    }

    /// 文字の大きさと色を全体に反映する（行間も大きさに合わせて変える）
    static func applyStyle(size: CGFloat, night: Bool, to tv: NSTextView) {
        let palette = Palette(night: night)
        tv.insertionPointColor = palette.caretColor
        tv.selectedTextAttributes = [.backgroundColor: palette.selectionColor]
        let font = NSFont(name: "HiraMinProN-W3", size: size) ?? .systemFont(ofSize: size)
        let para = NSMutableParagraphStyle()
        para.lineSpacing = size * 0.57
        let color = palette.textColor
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font, .foregroundColor: color, .paragraphStyle: para, .kern: size * 0.03,
        ]
        tv.font = font
        tv.textColor = color
        tv.defaultParagraphStyle = para
        tv.typingAttributes = attrs
        if let storage = tv.textStorage {
            storage.beginEditing()
            storage.setAttributes(attrs, range: NSRange(location: 0, length: storage.length))
            storage.endEditing()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: WritingView
        var appliedFontSize: CGFloat = 0
        var appliedNight = false
        init(_ parent: WritingView) { self.parent = parent }

        func textDidChange(_ notification: Notification) {
            guard let tv = notification.object as? NSTextView else { return }
            parent.text = tv.string
        }
    }
}

final class TypingTextView: NSTextView {
    var onKey: ((KeyKind) -> Void)?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.window?.makeFirstResponder(self)
            self.scrollToEndOfDocument(nil)
        }
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if !flags.contains(.command) && !flags.contains(.control) {
            switch event.keyCode {
            case 51, 117: onKey?(.delete)          // delete / forward delete
            case 36, 76: onKey?(.newline)          // return / enter
            case 123, 124, 125, 126: break         // 矢印キーは無音
            case 53: break                         // esc
            default: onKey?(.character)
            }
            NSCursor.setHiddenUntilMouseMoves(true)
        }
        super.keyDown(with: event)
    }
}
