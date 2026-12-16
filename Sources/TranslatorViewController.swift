import AppKit
import Translation

final class TranslatorViewController: NSViewController, NSTextViewDelegate {
    static let glassInsets = NSEdgeInsets(top: 12, left: 24, bottom: 36, right: 24)

    var onClose: (() -> Void)?
    var onResize: ((NSSize) -> Void)?

    private static var lastText = ""
    private static let detectID = "auto"
    private static let downloadID = "download"
    private var hint: String {
        (Settings.closeOnCopy ? "↩ copy & close" : "↩ copy") + " · ⇧↩ new line · esc close"
    }
    private let minHeight: CGFloat = 22
    private let maxHeight: CGFloat = 220

    private let sourcePopup = NSPopUpButton()
    private let targetPopup = NSPopUpButton()
    private let inputScroll = NSTextView.scrollableTextView()
    private let outputScroll = NSTextView.scrollableTextView()
    private let footer = NSTextField(labelWithString: "")
    private let copyButton = NSButton()
    private let clearButton = NSButton()
    private let outputCard = RoundedFillView(cornerRadius: 16)

    private static let translationColor = NSColor(name: nil) { appearance in
        let accent = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue
        return isDark(appearance)
            ? accent.blended(withFraction: 0.55, of: .white) ?? accent
            : accent.blended(withFraction: 0.2, of: .black) ?? accent
    }

    private static let translationCardColor = NSColor(name: nil) { appearance in
        isDark(appearance) ? NSColor.black.withAlphaComponent(0.3) : .quaternarySystemFill
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }
    private var inputHeight: NSLayoutConstraint!
    private var outputHeight: NSLayoutConstraint!
    private var inputView: NSTextView { inputScroll.documentView as! NSTextView }
    private var outputView: NSTextView { outputScroll.documentView as! NSTextView }

    private var languages: [Language] = []
    private var detected: Language?
    private var session: TranslationSession?
    private var sessionKey = ""
    private var pending: Task<Void, Never>?
    private var undoObservers: [NSObjectProtocol] = []

    private struct NotReady: Error {
        let message: String
    }

    override func loadView() {
        for popup in [sourcePopup, targetPopup] {
            popup.bezelStyle = .glass
            popup.borderShape = .capsule
            popup.target = self
            popup.action = #selector(languageChanged)
        }
        let swap = glassButton("arrow.left.arrow.right", "Swap languages", #selector(swapLanguages))
        let header = NSStackView(views: [sourcePopup, swap, targetPopup])
        header.distribution = .fill
        header.spacing = 8

        configure(inputView, editable: true, inset: 12)
        configure(outputView, editable: false, inset: 0)
        outputView.font = .systemFont(ofSize: 14, weight: .medium)
        outputView.textColor = Self.translationColor
        inputView.delegate = self

        setUpSmallGlassButton(clearButton, symbol: "xmark", toolTip: "Clear", action: #selector(clearInput))
        let inputRow = NSStackView(views: [inputScroll, clearButton])
        inputRow.alignment = .top
        inputRow.distribution = .fill
        inputRow.spacing = 8
        inputRow.edgeInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 8)

        setUpSmallGlassButton(copyButton, symbol: "doc.on.doc", toolTip: "Copy translation", action: #selector(copyTranslation))
        let outputRow = NSStackView(views: [outputScroll, copyButton])
        outputRow.alignment = .top
        outputRow.distribution = .fill
        outputRow.spacing = 8
        outputCard.addSubview(outputRow)
        outputRow.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            outputRow.leadingAnchor.constraint(equalTo: outputCard.leadingAnchor, constant: 12),
            outputRow.trailingAnchor.constraint(equalTo: outputCard.trailingAnchor, constant: -8),
            outputRow.topAnchor.constraint(equalTo: outputCard.topAnchor, constant: 8),
            outputRow.bottomAnchor.constraint(equalTo: outputCard.bottomAnchor, constant: -8),
        ])

        footer.font = .systemFont(ofSize: 11)
        footer.lineBreakMode = .byTruncatingTail
        footer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let rows = [header, inputRow, outputCard, footer]
        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(12, after: inputRow)
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 12, right: 14)
        for row in rows {
            row.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -28).isActive = true
        }
        sourcePopup.widthAnchor.constraint(equalTo: targetPopup.widthAnchor).isActive = true
        inputHeight = inputScroll.heightAnchor.constraint(equalToConstant: minHeight)
        outputHeight = outputScroll.heightAnchor.constraint(equalToConstant: minHeight)

        let glass = NSGlassEffectView()
        glass.cornerRadius = 24
        stack.translatesAutoresizingMaskIntoConstraints = false
        glass.contentView = stack
        NSLayoutConstraint.activate([
            inputHeight, outputHeight,
            stack.widthAnchor.constraint(equalToConstant: 420),
            stack.leadingAnchor.constraint(equalTo: glass.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: glass.trailingAnchor),
            stack.topAnchor.constraint(equalTo: glass.topAnchor),
            stack.bottomAnchor.constraint(equalTo: glass.bottomAnchor),
        ])

        let root = NSView()
        let insets = Self.glassInsets
        glass.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(glass)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: insets.left),
            glass.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -insets.right),
            glass.topAnchor.constraint(equalTo: root.topAnchor, constant: insets.top),
            glass.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -insets.bottom),
        ])
        view = root

        fill(with: [Languages.source, Languages.target])
        setOutput("")
        showHint()
        Task { [weak self] in
            let all = await Languages.installed()
            self?.fill(with: all)
        }
    }

    private func glassButton(_ symbol: String, _ toolTip: String, _ action: Selector) -> NSButton {
        let button = NSButton(image: NSImage(systemSymbolName: symbol, accessibilityDescription: toolTip)!, target: self, action: action)
        button.bezelStyle = .glass
        button.borderShape = .circle
        button.toolTip = toolTip
        return button
    }

    private func setUpSmallGlassButton(_ button: NSButton, symbol: String, toolTip: String, action: Selector) {
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: toolTip)
        button.bezelStyle = .glass
        button.borderShape = .circle
        button.controlSize = .small
        button.toolTip = toolTip
        button.target = self
        button.action = action
    }

    private func configure(_ textView: NSTextView, editable: Bool, inset: CGFloat) {
        textView.isEditable = editable
        textView.isRichText = false
        textView.allowsUndo = editable
        textView.drawsBackground = false
        textView.font = .systemFont(ofSize: 14)
        textView.textContainerInset = NSSize(width: inset, height: 2)
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.enclosingScrollView?.drawsBackground = false
        textView.enclosingScrollView?.borderType = .noBorder
        textView.enclosingScrollView?.autohidesScrollers = true
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(inputView)
        inputView.string = Self.lastText
        inputView.selectAll(nil)
        contentDidChange()
        scheduleTranslation(after: 0)
        if let undoManager = inputView.undoManager {
            undoObservers = [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange].map { name in
                NotificationCenter.default.addObserver(forName: name, object: undoManager, queue: .main) { [weak self] _ in
                    self?.inputChanged()
                }
            }
        }
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        pending?.cancel()
        session?.cancel()
        session = nil
        undoObservers.forEach(NotificationCenter.default.removeObserver)
        undoObservers = []
    }

    private func fill(with list: [Language]) {
        languages = list
        sourcePopup.removeAllItems()
        let detectItem = NSMenuItem(title: detectTitle, action: nil, keyEquivalent: "")
        detectItem.representedObject = Self.detectID
        sourcePopup.menu?.addItem(detectItem)
        sourcePopup.menu?.addItem(.separator())
        addLanguages(to: sourcePopup, selected: Languages.source)
        if Languages.detectSource {
            sourcePopup.select(detectItem)
        }
        targetPopup.removeAllItems()
        addLanguages(to: targetPopup, selected: Languages.target)
    }

    private func addLanguages(to popup: NSPopUpButton, selected: Language) {
        var list = languages
        if !list.contains(selected) {
            list.append(selected)
        }
        for language in list {
            let item = NSMenuItem(title: language.name, action: nil, keyEquivalent: "")
            item.representedObject = language.id
            popup.menu?.addItem(item)
            if language == selected {
                popup.select(item)
            }
        }
        popup.menu?.addItem(.separator())
        let download = NSMenuItem(title: "Download More Languages…", action: nil, keyEquivalent: "")
        download.representedObject = Self.downloadID
        popup.menu?.addItem(download)
    }

    private var detectTitle: String {
        detected.map { "Detected: \($0.name)" } ?? "Detect Language"
    }

    private func setDetected(_ language: Language?) {
        detected = language
        sourcePopup.item(at: 0)?.title = detectTitle
        sourcePopup.synchronizeTitleAndSelectedItem()
    }

    @objc private func languageChanged(_ sender: NSPopUpButton) {
        guard let id = sender.selectedItem?.representedObject as? String else { return }
        if id == Self.downloadID {
            fill(with: languages)
            Languages.openSettings()
            return
        }
        if sender === targetPopup {
            Languages.target = Language(id: id)
        } else if id == Self.detectID {
            Languages.detectSource = true
        } else {
            Languages.detectSource = false
            Languages.source = Language(id: id)
        }
        scheduleTranslation(after: 0)
    }

    @objc private func swapLanguages() {
        if Languages.detectSource {
            guard let detected else { return }
            Languages.target = detected
        } else {
            (Languages.source, Languages.target) = (Languages.target, Languages.source)
        }
        fill(with: languages)
        if !outputView.string.isEmpty {
            inputView.string = outputView.string
        }
        view.window?.makeFirstResponder(inputView)
        contentDidChange()
        scheduleTranslation(after: 0)
    }

    @objc private func clearInput() {
        let range = NSRange(location: 0, length: (inputView.string as NSString).length)
        inputView.breakUndoCoalescing()
        if inputView.shouldChangeText(in: range, replacementString: "") {
            inputView.replaceCharacters(in: range, with: "")
            inputView.didChangeText()
            inputView.undoManager?.setActionName("Clear")
        }
        inputView.breakUndoCoalescing()
        view.window?.makeFirstResponder(inputView)
    }

    @objc private func copyTranslation() {
        guard copyToPasteboard() else { return }
        finishCopy()
    }

    private func finishCopy() {
        if Settings.closeOnCopy {
            onClose?()
            return
        }
        copyButton.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: "Copied")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.copyButton.image = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: "Copy translation")
        }
    }

    private func copyToPasteboard() -> Bool {
        let translation = outputView.string
        guard !translation.isEmpty else { return false }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(translation, forType: .string)
        return true
    }

    func textDidChange(_ notification: Notification) {
        inputChanged()
    }

    private func inputChanged() {
        contentDidChange()
        scheduleTranslation(after: 0.25)
    }

    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true {
                textView.insertNewlineIgnoringFieldEditor(nil)
            } else {
                copyWhenReady()
            }
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            onClose?()
            return true
        default:
            return false
        }
    }

    private func copyWhenReady() {
        let current = pending
        Task { [weak self] in
            await current?.value
            guard let self, self.copyToPasteboard() else { return }
            self.finishCopy()
        }
    }

    private func setOutput(_ text: String) {
        outputView.string = text
        copyButton.isEnabled = !text.isEmpty
        outputCard.fillColor = text.isEmpty ? .quinarySystemFill : Self.translationCardColor
        contentDidChange()
    }

    private func contentDidChange() {
        clearButton.isEnabled = !inputView.string.isEmpty
        view.layoutSubtreeIfNeeded()
        inputHeight.constant = fittedHeight(inputView)
        outputHeight.constant = fittedHeight(outputView)
        preferredContentSize = view.fittingSize
        onResize?(preferredContentSize)
        inputView.scrollRangeToVisible(inputView.selectedRange())
    }

    private func fittedHeight(_ textView: NSTextView) -> CGFloat {
        var height: CGFloat = 0
        if let layout = textView.textLayoutManager {
            layout.ensureLayout(for: layout.documentRange)
            height = layout.usageBoundsForTextContainer.height
        } else if let layout = textView.layoutManager, let container = textView.textContainer {
            layout.ensureLayout(for: container)
            height = layout.usedRect(for: container).height
        }
        height = ceil(height + textView.textContainerInset.height * 2)
        return min(max(height, minHeight), maxHeight)
    }

    private func scheduleTranslation(after delay: Double) {
        pending?.cancel()
        let text = inputView.string
        Self.lastText = text
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            setDetected(nil)
            setOutput("")
            showHint()
            return
        }
        pending = Task { [weak self] in
            if delay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            guard !Task.isCancelled, let self else { return }
            await self.translate(text)
        }
    }

    private func translate(_ text: String) async {
        do {
            let session = try await currentSession(for: text)
            let response = try await session.translate(text)
            guard !Task.isCancelled else { return }
            setOutput(response.targetText)
            showHint()
        } catch let error as NotReady {
            guard !Task.isCancelled else { return }
            setOutput("")
            showError(error.message)
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            showError(error.localizedDescription)
        }
    }

    private func currentSession(for text: String) async throws -> TranslationSession {
        let target = Languages.target
        var source = Languages.source
        if Languages.detectSource {
            guard let found = Languages.detect(in: text) else {
                setDetected(nil)
                throw NotReady(message: "Can't detect the language yet.")
            }
            setDetected(found)
            source = found
            if source == target {
                throw NotReady(message: "The text is already in \(target.name).")
            }
        } else {
            setDetected(nil)
        }
        if source == target {
            throw NotReady(message: "Pick two different languages.")
        }

        let key = source.id + ">" + target.id
        if let session, sessionKey == key { return session }
        session?.cancel()
        session = nil

        switch await LanguageAvailability(preferredStrategy: Languages.strategy).status(from: source.locale, to: target.locale) {
        case .installed:
            let session = TranslationSession(installedSource: source.locale, target: target.locale, preferredStrategy: Languages.strategy)
            self.session = session
            sessionKey = key
            return session
        case .supported:
            throw NotReady(message: "\(source.name) → \(target.name) isn't downloaded. Pick Download More Languages… in the list.")
        case .unsupported:
            throw NotReady(message: "\(source.name) → \(target.name) is not supported.")
        @unknown default:
            throw NotReady(message: "\(source.name) → \(target.name) is not available.")
        }
    }

    private func showHint() {
        footer.stringValue = hint
        footer.textColor = .tertiaryLabelColor
        footer.toolTip = nil
    }

    private func showError(_ message: String) {
        footer.stringValue = message
        footer.textColor = .systemRed
        footer.toolTip = message
    }
}
