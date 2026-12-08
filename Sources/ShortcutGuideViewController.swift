// Notch Tray — GPL-3.0.
import AppKit

private let guideAccent = NSColor(calibratedRed: 0.56, green: 0.91, blue: 0.73, alpha: 1)

private func guideLabel(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular,
                        color: NSColor = .white) -> NSTextField {
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = color
    field.lineBreakMode = .byTruncatingTail
    field.usesSingleLineMode = true
    return field
}

final class ShortcutKeyPillView: NSView {
    override var isFlipped: Bool { true }
    let textField: NSTextField

    init(keys: String, maxWidth: CGFloat) {
        textField = guideLabel(keys, size: 12, weight: .medium, color: .white)
        textField.alignment = .center
        textField.sizeToFit()
        let textSize = textField.fittingSize
        let pillWidth = min(maxWidth, max(44, ceil(textSize.width) + 16))
        let pillHeight: CGFloat = 22
        super.init(frame: NSRect(x: 0, y: 0, width: pillWidth, height: pillHeight))
        wantsLayer = true
        layer?.cornerRadius = 5
        layer?.backgroundColor = NSColor.white.withAlphaComponent(0.10).cgColor
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.09).cgColor
        toolTip = keys
        let labelHeight = ceil(textSize.height)
        let labelWidth = max(1, pillWidth - 10)
        textField.frame = NSRect(x: 5, y: round((pillHeight - labelHeight) / 2), width: labelWidth, height: labelHeight)
        addSubview(textField)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:)") }
}

private final class SidebarGroupButton: NSButton {
    override var isFlipped: Bool { true }
    private let iconView = NSImageView()
    private let titleLabel: NSTextField
    private let countLabel: NSTextField
    private var isSelectedGroup = false

    init(title: String, symbolName: String, countText: String, hasSelected: Bool,
         isSelected: Bool, width: CGFloat, target: AnyObject?, action: Selector) {
        titleLabel = guideLabel(title, size: 12.5, weight: isSelected ? .medium : .regular,
                                color: isSelected ? .white : NSColor.white.withAlphaComponent(0.84))
        countLabel = guideLabel(countText, size: 11, weight: hasSelected ? .medium : .regular,
                                color: hasSelected ? guideAccent : NSColor.white.withAlphaComponent(0.42))
        countLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: hasSelected ? .medium : .regular)
        isSelectedGroup = isSelected
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 28))
        setButtonType(.momentaryChange)
        isBordered = false
        self.title = ""
        self.target = target
        self.action = action
        setAccessibilityLabel(title)
        wantsLayer = true
        layer?.cornerRadius = 7
        layer?.backgroundColor = isSelected ? NSColor.white.withAlphaComponent(0.12).cgColor : NSColor.clear.cgColor

        let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        iconView.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        iconView.contentTintColor = isSelected ? guideAccent : NSColor.white.withAlphaComponent(0.65)
        iconView.frame = NSRect(x: 8, y: 6, width: 16, height: 16)
        addSubview(iconView)

        countLabel.sizeToFit()
        let countSize = countLabel.fittingSize
        let countWidth = ceil(countSize.width)
        let countHeight = ceil(countSize.height)
        countLabel.frame = NSRect(x: width - countWidth - 9, y: round((28 - countHeight) / 2),
                                  width: countWidth, height: countHeight)
        addSubview(countLabel)

        let titleHeight = ceil(titleLabel.fittingSize.height)
        let titleX: CGFloat = 29
        titleLabel.frame = NSRect(x: titleX, y: round((28 - titleHeight) / 2),
                                  width: max(20, countLabel.frame.minX - titleX - 6), height: titleHeight)
        addSubview(titleLabel)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:)") }

    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(convert(point, from: superview)) ? self : nil
    }
}

final class ShortcutGuideViewController: NSViewController, NSSearchFieldDelegate {
    private enum Page { case list, settings, add }
    private var page: Page = .list
    private var settings: ShortcutGuideSettings
    private var draft: ShortcutGuideSettings
    private let sizeLimit: NSSize
    private weak var popover: NSPopover?
    private let save: (ShortcutGuideSettings) throws -> Void
    private let dismiss: () -> Void

    // Add form controls
    private let titleField = NSTextField()
    private let keysField = NSTextField()
    private let groupPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let addCommand = NSButton(title: "Добавить", target: nil, action: nil)
    private lazy var entryModeButton = button("Ввести текстом", #selector(switchEntryMode))
    private var recordsKeyPress = true

    // Settings state & persistent subviews (kept alive while typing in search)
    private var selectedGroup: GuideGroup? = nil
    private var searchQuery = ""
    private var settingsScrollOffset: CGFloat = 0
    private var pendingScrollCommandId: String?
    private let searchField = NSSearchField()
    private var sidebarScrollView: NSScrollView?
    private var settingsListScrollView: NSScrollView?
    private var scopeTitleLabel: NSTextField?
    private var scopeToggleButton: NSButton?
    private var footerCountLabel: NSTextField?

    private var keyMonitor: Any?

    private static let rowHeight: CGFloat = 32
    private static let groupHeaderHeight: CGFloat = 24
    private static let cardVerticalPadding: CGFloat = 4
    private static let groupGap: CGFloat = 12
    private static let twoColumnThreshold = 10

    init(settings: ShortcutGuideSettings, sizeLimit: NSSize, popover: NSPopover,
         save: @escaping (ShortcutGuideSettings) throws -> Void, dismiss: @escaping () -> Void) {
        self.settings = settings
        draft = settings
        self.sizeLimit = sizeLimit
        self.popover = popover
        self.save = save
        self.dismiss = dismiss
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:)") }

    override func loadView() {
        view = FlippedView()
        view.appearance = NSAppearance(named: .darkAqua)
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor(calibratedWhite: 0.13, alpha: 1).cgColor
        showPage()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if preferredContentSize.height > availableHeight { showPage() }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // AppKit can address popover input to its nonactivating parent panel.
            guard let self, let window = self.view.window, let target = event.window ?? NSApp.keyWindow,
                  target === window || target === window.parent,
                  window.attachedSheet == nil, target.attachedSheet == nil else { return event }
            if self.recordKeyPress(event, in: window) { return nil }
            guard event.keyCode == 53 else { return event }
            if self.page == .settings, !self.searchQuery.isEmpty {
                self.searchQuery = ""
                self.searchField.stringValue = ""
                self.refreshSettingsContent(targetScrollY: 0)
                return nil
            }
            self.dismiss()
            return nil
        }
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor); self.keyMonitor = nil }
    }

    private func button(_ title: String, _ action: Selector, prominent: Bool = false) -> NSButton {
        let result = NSButton(title: title, target: self, action: action)
        result.bezelStyle = .rounded
        result.controlSize = .small
        if prominent {
            result.bezelColor = .controlAccentColor
        }
        result.sizeToFit()
        return result
    }

    private var availableHeight: CGFloat {
        guard let window = view.window, let popover else { return sizeLimit.height }
        let frameOverhead = max(0, window.frame.height - popover.contentSize.height)
        return sizeLimit.height - frameOverhead
    }

    private func applySize(_ size: NSSize) {
        let clamped = NSSize(width: min(size.width, sizeLimit.width), height: min(size.height, availableHeight))
        if view.window != nil, let popover {
            popover.contentSize = clamped
        } else {
            view.setFrameSize(clamped)
        }
        preferredContentSize = clamped
    }

    private func showPage() {
        view.subviews.forEach { $0.removeFromSuperview() }
        sidebarScrollView = nil
        settingsListScrollView = nil
        scopeTitleLabel = nil
        scopeToggleButton = nil
        footerCountLabel = nil

        switch page {
        case .list:
            showReadingPage()
        case .settings:
            showSettingsPage()
        case .add:
            showAddPage()
        }
    }

    // MARK: - Reading Mode (Grouped Cheat Sheet)

    private func showReadingPage() {
        let visible = settings.visibleCommands
        let groups = settings.visibleGroups()
        let useTwoColumns = visible.count > Self.twoColumnThreshold && sizeLimit.width >= 600
        let width: CGFloat = useTwoColumns
            ? min(sizeLimit.width, max(660, min(740, round(sizeLimit.width * 0.44))))
            : min(436, sizeLimit.width)
        let headerHeight: CGFloat = 48
        let footerHeight: CGFloat = 38
        let scrollInsetX: CGFloat = 14
        let scrollWidth = width - scrollInsetX * 2

        let contentDoc = buildReadingDocument(groups: groups, totalVisible: visible.count,
                                              width: scrollWidth, twoColumns: useTwoColumns)
        let contentHeight = max(56, contentDoc.frame.height)
        let totalHeight = min(availableHeight, headerHeight + contentHeight + footerHeight)
        applySize(NSSize(width: width, height: totalHeight))

        // Header
        let heading = guideLabel("Горячие клавиши Mac", size: 16, weight: .semibold)
        heading.sizeToFit()
        let headingHeight = ceil(heading.fittingSize.height)
        heading.frame = NSRect(x: 16, y: round((headerHeight - headingHeight) / 2),
                               width: width - 160, height: headingHeight)
        view.addSubview(heading)

        let close = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Закрыть")!,
                             target: self, action: #selector(closeGuide))
        close.isBordered = false
        close.contentTintColor = .secondaryLabelColor
        close.setAccessibilityLabel("Закрыть памятку")
        close.frame = NSRect(x: width - 38, y: round((headerHeight - 24) / 2), width: 24, height: 24)
        view.addSubview(close)

        let configure = button("Настроить", #selector(configureList))
        configure.frame.origin = NSPoint(x: close.frame.minX - configure.frame.width - 8,
                                         y: round((headerHeight - configure.frame.height) / 2))
        view.addSubview(configure)

        let topRule = makeSeparator(frame: NSRect(x: 0, y: headerHeight - 1, width: width, height: 1))
        view.addSubview(topRule)

        // Scrollable grouped content
        let scrollHeight = max(40, preferredContentSize.height - headerHeight - footerHeight)
        let scroll = NSScrollView(frame: NSRect(x: scrollInsetX, y: headerHeight, width: scrollWidth, height: scrollHeight))
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .overlay
        scroll.documentView = contentDoc
        view.addSubview(scroll)

        // Footer legend
        let footerY = preferredContentSize.height - footerHeight
        let footerBg = FlippedView(frame: NSRect(x: 0, y: footerY, width: width, height: footerHeight))
        footerBg.wantsLayer = true
        footerBg.layer?.backgroundColor = NSColor(calibratedWhite: 0.11, alpha: 1).cgColor
        footerBg.addSubview(makeSeparator(frame: NSRect(x: 0, y: 0, width: width, height: 1)))

        let legend = guideLabel("⌘ Command    ⇧ Shift    ⌥ Option    ⌃ Control    ⌫ Delete",
                                size: 11, color: .secondaryLabelColor)
        legend.sizeToFit()
        let legendHeight = ceil(legend.fittingSize.height)
        legend.frame = NSRect(x: 16, y: round((footerHeight - legendHeight) / 2),
                              width: width - 32, height: legendHeight)
        footerBg.addSubview(legend)
        view.addSubview(footerBg)
    }

    private func buildReadingDocument(groups: [(group: GuideGroup, commands: [GuideCommand])],
                                      totalVisible: Int, width: CGFloat, twoColumns: Bool) -> FlippedView {
        let doc = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: 56))
        if totalVisible == 0 {
            let empty = guideLabel("Выберите команды в «Настроить».", size: 13, color: .secondaryLabelColor)
            empty.sizeToFit()
            let h = ceil(empty.fittingSize.height)
            empty.frame = NSRect(x: 4, y: round((56 - h) / 2), width: width - 8, height: h)
            doc.addSubview(empty)
            return doc
        }

        let topPad: CGFloat = 10
        let bottomPad: CGFloat = 10

        if !twoColumns {
            var y = topPad
            for (index, entry) in groups.enumerated() {
                let section = makeReadingGroupSection(group: entry.group, commands: entry.commands, width: width)
                section.frame.origin = NSPoint(x: 0, y: y)
                doc.addSubview(section)
                y += section.frame.height
                if index + 1 < groups.count { y += Self.groupGap }
            }
            doc.setFrameSize(NSSize(width: width, height: y + bottomPad))
            return doc
        }

        let colGap: CGFloat = 16
        let colWidth = floor((width - colGap) / 2)

        if groups.count == 1 {
            // Single large group: one header spanning full width, rows split evenly across two columns.
            let entry = groups[0]
            var y = topPad
            let header = makeGroupHeaderView(group: entry.group, countText: nil, width: width)
            header.frame.origin = NSPoint(x: 0, y: y)
            doc.addSubview(header)
            y += header.frame.height + 4

            let split = (entry.commands.count + 1) / 2
            let leftItems = Array(entry.commands.prefix(split))
            let rightItems = Array(entry.commands.dropFirst(split))
            let leftCard = makeReadingRowsCard(commands: leftItems, width: colWidth)
            leftCard.frame.origin = NSPoint(x: 0, y: y)
            doc.addSubview(leftCard)
            let rightCard = makeReadingRowsCard(commands: rightItems, width: colWidth)
            rightCard.frame.origin = NSPoint(x: colWidth + colGap, y: y)
            doc.addSubview(rightCard)

            let finalHeight = y + max(leftCard.frame.height, rightCard.frame.height) + bottomPad
            doc.setFrameSize(NSSize(width: width, height: finalHeight))
            return doc
        }

        // Multiple groups: balance whole group cards across two columns by height.
        var leftY = topPad
        var rightY = topPad
        for entry in groups {
            let section = makeReadingGroupSection(group: entry.group, commands: entry.commands, width: colWidth)
            if leftY <= rightY {
                section.frame.origin = NSPoint(x: 0, y: leftY)
                leftY += section.frame.height + Self.groupGap
            } else {
                section.frame.origin = NSPoint(x: colWidth + colGap, y: rightY)
                rightY += section.frame.height + Self.groupGap
            }
            doc.addSubview(section)
        }
        let maxY = max(leftY, rightY) - Self.groupGap + bottomPad
        doc.setFrameSize(NSSize(width: width, height: max(56, maxY)))
        return doc
    }

    private func makeReadingGroupSection(group: GuideGroup, commands: [GuideCommand], width: CGFloat) -> FlippedView {
        let header = makeGroupHeaderView(group: group, countText: nil, width: width)
        let card = makeReadingRowsCard(commands: commands, width: width)
        let totalHeight = header.frame.height + 4 + card.frame.height
        let container = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: totalHeight))
        header.frame.origin = .zero
        card.frame.origin = NSPoint(x: 0, y: header.frame.height + 4)
        container.addSubview(header)
        container.addSubview(card)
        return container
    }

    private func makeReadingRowsCard(commands: [GuideCommand], width: CGFloat) -> FlippedView {
        let cardHeight = CGFloat(commands.count) * Self.rowHeight + Self.cardVerticalPadding * 2
        let card = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: cardHeight))
        card.wantsLayer = true
        card.layer?.cornerRadius = 8
        card.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.035).cgColor
        card.layer?.borderWidth = 0.5
        card.layer?.borderColor = NSColor.white.withAlphaComponent(0.07).cgColor

        for (index, command) in commands.enumerated() {
            let y = Self.cardVerticalPadding + CGFloat(index) * Self.rowHeight
            let row = makeReadingRow(command: command, width: width, showSeparator: index + 1 < commands.count)
            row.frame.origin = NSPoint(x: 0, y: y)
            card.addSubview(row)
        }
        return card
    }

    private func makeReadingRow(command: GuideCommand, width: CGFloat, showSeparator: Bool) -> FlippedView {
        let row = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: Self.rowHeight))
        let horizontalPad: CGFloat = 10
        let pill = ShortcutKeyPillView(keys: command.keys, maxWidth: width * 0.44)
        pill.frame.origin = NSPoint(x: width - pill.frame.width - horizontalPad,
                                    y: round((Self.rowHeight - pill.frame.height) / 2))
        row.addSubview(pill)

        let title = guideLabel(command.title, size: 13)
        title.sizeToFit()
        let titleHeight = ceil(title.fittingSize.height)
        title.frame = NSRect(x: horizontalPad, y: round((Self.rowHeight - titleHeight) / 2),
                             width: max(20, pill.frame.minX - horizontalPad - 10), height: titleHeight)
        title.toolTip = command.title
        row.addSubview(title)

        if showSeparator {
            row.addSubview(makeSeparator(frame: NSRect(x: horizontalPad, y: Self.rowHeight - 1,
                                                       width: width - horizontalPad * 2, height: 1)))
        }
        return row
    }

    private func makeGroupHeaderView(group: GuideGroup, countText: String?, width: CGFloat) -> FlippedView {
        let container = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: Self.groupHeaderHeight))
        let config = NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold)
        let icon = NSImageView(frame: NSRect(x: 2, y: round((Self.groupHeaderHeight - 14) / 2), width: 14, height: 14))
        icon.image = NSImage(systemSymbolName: group.symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        icon.contentTintColor = guideAccent.withAlphaComponent(0.85)
        container.addSubview(icon)

        var rightLimit = width - 4
        if let countText {
            let count = guideLabel(countText, size: 11, color: NSColor.white.withAlphaComponent(0.45))
            count.sizeToFit()
            let ch = ceil(count.fittingSize.height)
            let cw = ceil(count.fittingSize.width)
            count.frame = NSRect(x: width - cw - 4, y: round((Self.groupHeaderHeight - ch) / 2), width: cw, height: ch)
            container.addSubview(count)
            rightLimit = count.frame.minX - 8
        }

        let title = guideLabel(group.title.uppercased(), size: 11, weight: .semibold,
                               color: NSColor.white.withAlphaComponent(0.58))
        title.sizeToFit()
        let th = ceil(title.fittingSize.height)
        title.frame = NSRect(x: 21, y: round((Self.groupHeaderHeight - th) / 2),
                             width: max(20, rightLimit - 21), height: th)
        container.addSubview(title)
        return container
    }

    // MARK: - Wide Settings Mode (Variant A: Sidebar + List)

    private func showSettingsPage() {
        let width = min(sizeLimit.width, max(720, min(820, round(sizeLimit.width * 0.46))))
        let height = min(availableHeight, max(480, min(640, round(availableHeight * 0.84))))
        applySize(NSSize(width: width, height: height))

        let actualWidth = preferredContentSize.width
        let actualHeight = preferredContentSize.height
        let headerHeight: CGFloat = 50
        let footerHeight: CGFloat = 42
        let bodyHeight = max(120, actualHeight - headerHeight - footerHeight)
        let sidebarWidth: CGFloat = min(248, max(228, round(actualWidth * 0.33)))
        let rightWidth = actualWidth - sidebarWidth

        // Header
        let heading = guideLabel("Настроить памятку", size: 16, weight: .semibold)
        heading.sizeToFit()
        let hh = ceil(heading.fittingSize.height)
        heading.frame = NSRect(x: 16, y: round((headerHeight - hh) / 2), width: 200, height: hh)
        view.addSubview(heading)

        let done = button("Готово", #selector(finish), prominent: true)
        done.frame.origin = NSPoint(x: actualWidth - done.frame.width - 16,
                                    y: round((headerHeight - done.frame.height) / 2))
        view.addSubview(done)

        let searchWidth = min(230, max(140, done.frame.minX - heading.frame.maxX - 24))
        searchField.frame = NSRect(x: done.frame.minX - searchWidth - 10,
                                   y: round((headerHeight - 24) / 2),
                                   width: searchWidth, height: 24)
        searchField.controlSize = .small
        searchField.placeholderString = "Поиск команды или ⌘…"
        searchField.stringValue = searchQuery
        searchField.delegate = self
        searchField.target = self
        searchField.action = #selector(searchChanged(_:))
        searchField.setAccessibilityLabel("Поиск сочетаний")
        view.addSubview(searchField)

        view.addSubview(makeSeparator(frame: NSRect(x: 0, y: headerHeight - 1, width: actualWidth, height: 1)))

        // Left sidebar container
        let sidebarBg = FlippedView(frame: NSRect(x: 0, y: headerHeight, width: sidebarWidth, height: bodyHeight))
        sidebarBg.wantsLayer = true
        sidebarBg.layer?.backgroundColor = NSColor(calibratedWhite: 0.105, alpha: 1).cgColor
        view.addSubview(sidebarBg)

        let sideScroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: sidebarWidth - 1, height: bodyHeight))
        sideScroll.drawsBackground = false
        sideScroll.hasVerticalScroller = true
        sideScroll.autohidesScrollers = true
        sideScroll.scrollerStyle = .overlay
        sidebarBg.addSubview(sideScroll)
        sidebarScrollView = sideScroll

        sidebarBg.addSubview(makeSeparator(frame: NSRect(x: sidebarWidth - 1, y: 0, width: 1, height: bodyHeight)))

        // Right pane: subheader + command list
        let subheaderHeight: CGFloat = 32
        let subheader = FlippedView(frame: NSRect(x: sidebarWidth, y: headerHeight,
                                                  width: rightWidth, height: subheaderHeight))
        subheader.wantsLayer = true
        subheader.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.025).cgColor

        let scopeLabel = guideLabel("", size: 12, weight: .medium, color: NSColor.white.withAlphaComponent(0.85))
        scopeLabel.frame = NSRect(x: 14, y: 7, width: rightWidth - 150, height: 18)
        subheader.addSubview(scopeLabel)
        scopeTitleLabel = scopeLabel

        let toggleAll = NSButton(title: "Выбрать все здесь", target: self, action: #selector(toggleScopeSelection))
        toggleAll.isBordered = false
        toggleAll.font = .systemFont(ofSize: 11.5, weight: .medium)
        toggleAll.contentTintColor = guideAccent
        toggleAll.sizeToFit()
        toggleAll.frame.origin = NSPoint(x: rightWidth - toggleAll.frame.width - 14,
                                         y: round((subheaderHeight - toggleAll.frame.height) / 2))
        subheader.addSubview(toggleAll)
        scopeToggleButton = toggleAll

        subheader.addSubview(makeSeparator(frame: NSRect(x: 0, y: subheaderHeight - 1, width: rightWidth, height: 1)))
        view.addSubview(subheader)

        let listScroll = NSScrollView(frame: NSRect(x: sidebarWidth, y: headerHeight + subheaderHeight,
                                                    width: rightWidth, height: bodyHeight - subheaderHeight))
        listScroll.drawsBackground = false
        listScroll.hasVerticalScroller = true
        listScroll.autohidesScrollers = true
        listScroll.scrollerStyle = .overlay
        view.addSubview(listScroll)
        settingsListScrollView = listScroll

        // Bottom footer
        let footerY = actualHeight - footerHeight
        let footer = FlippedView(frame: NSRect(x: 0, y: footerY, width: actualWidth, height: footerHeight))
        footer.wantsLayer = true
        footer.layer?.backgroundColor = NSColor(calibratedWhite: 0.11, alpha: 1).cgColor
        footer.addSubview(makeSeparator(frame: NSRect(x: 0, y: 0, width: actualWidth, height: 1)))

        let add = button("＋ Добавить своё", #selector(startAdding))
        add.frame.origin = NSPoint(x: 16, y: round((footerHeight - add.frame.height) / 2))
        footer.addSubview(add)

        let reset = button("По умолчанию", #selector(resetDefaults))
        reset.frame.origin = NSPoint(x: add.frame.maxX + 8, y: round((footerHeight - reset.frame.height) / 2))
        footer.addSubview(reset)

        let countLabel = guideLabel("", size: 12, color: .secondaryLabelColor)
        countLabel.alignment = .right
        countLabel.frame = NSRect(x: reset.frame.maxX + 12, y: round((footerHeight - 16) / 2),
                                  width: max(80, actualWidth - reset.frame.maxX - 28), height: 16)
        footer.addSubview(countLabel)
        footerCountLabel = countLabel

        view.addSubview(footer)

        refreshSettingsContent(targetScrollY: settingsScrollOffset)
    }

    private func filteredDraftCommands() -> [GuideCommand] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = draft.commands
        guard !query.isEmpty else { return all }
        return all.filter { cmd in
            cmd.title.lowercased().contains(query) ||
            cmd.keys.lowercased().contains(query) ||
            cmd.group.title.lowercased().contains(query)
        }
    }

    private func scopedDraftCommands() -> [GuideCommand] {
        let filtered = filteredDraftCommands()
        guard let selectedGroup else { return filtered }
        return filtered.filter { $0.group == selectedGroup }
    }

    private func refreshSettingsContent(targetScrollY: CGFloat) {
        guard page == .settings, let sideScroll = sidebarScrollView, let listScroll = settingsListScrollView else { return }

        let savedSideY = sideScroll.contentView.bounds.minY

        // 1. Rebuild sidebar with fresh counters
        let sideWidth = sideScroll.contentSize.width
        let sidePad: CGFloat = 8
        let btnWidth = sideWidth - sidePad * 2
        var sideY: CGFloat = 8
        let sideDoc = FlippedView(frame: NSRect(x: 0, y: 0, width: sideWidth, height: 100))

        let allCmds = draft.commands
        let allVisible = allCmds.filter { !draft.hidden.contains($0.id) }.count
        let allBtn = SidebarGroupButton(title: "Все группы", symbolName: "square.grid.2x2",
                                        countText: "\(allVisible)/\(allCmds.count)",
                                        hasSelected: allVisible > 0, isSelected: selectedGroup == nil,
                                        width: btnWidth, target: self, action: #selector(selectAllGroups))
        allBtn.frame.origin = NSPoint(x: sidePad, y: sideY)
        sideDoc.addSubview(allBtn)
        sideY += allBtn.frame.height + 6

        sideDoc.addSubview(makeSeparator(frame: NSRect(x: sidePad + 4, y: sideY, width: btnWidth - 8, height: 1)))
        sideY += 7

        for (idx, group) in GuideGroup.allCases.enumerated() {
            let groupCmds = draft.commands(in: group)
            let selectedCount = groupCmds.filter { !draft.hidden.contains($0.id) }.count
            let btn = SidebarGroupButton(title: group.title, symbolName: group.symbolName,
                                         countText: "\(selectedCount)/\(groupCmds.count)",
                                         hasSelected: selectedCount > 0, isSelected: selectedGroup == group,
                                         width: btnWidth, target: self, action: #selector(selectGroup(_:)))
            btn.tag = idx
            btn.frame.origin = NSPoint(x: sidePad, y: sideY)
            sideDoc.addSubview(btn)
            sideY += btn.frame.height + 2
        }
        sideDoc.setFrameSize(NSSize(width: sideWidth, height: max(sideScroll.contentSize.height, sideY + 8)))
        sideScroll.documentView = sideDoc
        sideScroll.contentView.scroll(to: NSPoint(x: 0, y: min(savedSideY, max(0, sideDoc.bounds.height - sideScroll.contentSize.height))))

        // 2. Subheader & toggle-all button
        let scoped = scopedDraftCommands()
        let scopeName = selectedGroup?.title ?? "Все популярные сочетания"
        scopeTitleLabel?.stringValue = "\(scopeName) (\(scoped.count))"

        if let toggleAll = scopeToggleButton, let subheader = toggleAll.superview {
            toggleAll.isHidden = scoped.isEmpty
            let allChecked = !scoped.isEmpty && scoped.allSatisfy { !draft.hidden.contains($0.id) }
            toggleAll.title = allChecked ? "Снять все здесь" : "Выбрать все здесь"
            toggleAll.sizeToFit()
            toggleAll.frame.origin = NSPoint(x: subheader.bounds.width - toggleAll.frame.width - 14,
                                             y: round((subheader.bounds.height - toggleAll.frame.height) / 2))
        }

        // 3. Footer count
        footerCountLabel?.stringValue = "Показано в памятке: \(draft.visibleCommands.count)"

        // 4. Rebuild right command list
        let listWidth = listScroll.contentSize.width
        let insetX: CGFloat = 14
        let contentWidth = listWidth - insetX * 2
        let listDoc = FlippedView(frame: NSRect(x: 0, y: 0, width: listWidth, height: 60))
        var y: CGFloat = 8
        var scrollTargetRect: NSRect?

        let groupsToShow: [GuideGroup] = selectedGroup.map { [$0] } ?? GuideGroup.allCases
        var renderedAny = false

        for group in groupsToShow {
            let items = scoped.filter { $0.group == group }
            if items.isEmpty && selectedGroup == nil { continue }
            renderedAny = true

            if selectedGroup == nil {
                let selectedInGroup = items.filter { !draft.hidden.contains($0.id) }.count
                let header = makeGroupHeaderView(group: group, countText: "\(selectedInGroup) из \(items.count)", width: contentWidth)
                header.frame.origin = NSPoint(x: insetX, y: y)
                listDoc.addSubview(header)
                y += header.frame.height + 4
            }

            if items.isEmpty {
                let emptyText = group == .custom && searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "Пока нет своих сочетаний. Нажмите «＋ Добавить своё» ниже."
                    : "Ничего не найдено по запросу."
                let empty = guideLabel(emptyText, size: 12.5, color: .secondaryLabelColor)
                empty.sizeToFit()
                let eh = ceil(empty.fittingSize.height)
                empty.frame = NSRect(x: insetX, y: y + 12, width: contentWidth, height: eh)
                listDoc.addSubview(empty)
                y += eh + 24
                continue
            }

            for (index, command) in items.enumerated() {
                let row = makeSettingsRow(command: command, width: contentWidth,
                                          isCustom: draft.isCustom(command.id),
                                          showSeparator: index + 1 < items.count)
                row.frame.origin = NSPoint(x: insetX, y: y)
                listDoc.addSubview(row)
                if command.id == pendingScrollCommandId {
                    scrollTargetRect = row.frame
                }
                y += Self.rowHeight
            }
            y += selectedGroup == nil ? 12 : 8
        }

        if !renderedAny {
            let empty = guideLabel("Ничего не найдено по запросу.", size: 13, color: .secondaryLabelColor)
            empty.sizeToFit()
            let eh = ceil(empty.fittingSize.height)
            empty.frame = NSRect(x: insetX, y: 24, width: contentWidth, height: eh)
            listDoc.addSubview(empty)
            y = eh + 48
        }

        listDoc.setFrameSize(NSSize(width: listWidth, height: max(listScroll.contentSize.height, y)))
        listScroll.documentView = listDoc

        if let target = scrollTargetRect {
            pendingScrollCommandId = nil
            listDoc.scrollToVisible(target.insetBy(dx: 0, dy: -8))
        } else {
            let maxOffset = max(0, listDoc.bounds.height - listScroll.contentSize.height)
            listScroll.contentView.scroll(to: NSPoint(x: 0, y: min(max(0, targetScrollY), maxOffset)))
        }
        settingsScrollOffset = listScroll.contentView.bounds.minY
    }

    private func makeSettingsRow(command: GuideCommand, width: CGFloat, isCustom: Bool, showSeparator: Bool) -> FlippedView {
        let row = FlippedView(frame: NSRect(x: 0, y: 0, width: width, height: Self.rowHeight))
        var rightEdge = width

        if isCustom {
            let remove = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: "Удалить")!,
                                  target: self, action: #selector(removeCustomCommand(_:)))
            remove.isBordered = false
            remove.contentTintColor = .secondaryLabelColor
            remove.identifier = NSUserInterfaceItemIdentifier("delete:\(command.id)")
            remove.setAccessibilityLabel("Удалить \(command.title)")
            remove.toolTip = "Удалить своё сочетание"
            remove.frame = NSRect(x: rightEdge - 20, y: round((Self.rowHeight - 20) / 2), width: 20, height: 20)
            row.addSubview(remove)
            rightEdge = remove.frame.minX - 6
        }

        let pill = ShortcutKeyPillView(keys: command.keys, maxWidth: width * 0.42)
        pill.frame.origin = NSPoint(x: rightEdge - pill.frame.width,
                                    y: round((Self.rowHeight - pill.frame.height) / 2))
        row.addSubview(pill)

        let check = NSButton(checkboxWithTitle: command.title, target: self, action: #selector(toggleCommand(_:)))
        check.font = .systemFont(ofSize: 13)
        check.identifier = NSUserInterfaceItemIdentifier(command.id)
        check.state = draft.hidden.contains(command.id) ? .off : .on
        check.cell?.lineBreakMode = .byTruncatingTail
        check.toolTip = command.title
        let checkHeight = ceil(check.fittingSize.height)
        check.frame = NSRect(x: 2, y: round((Self.rowHeight - checkHeight) / 2),
                             width: max(20, pill.frame.minX - 12), height: checkHeight)
        row.addSubview(check)

        if showSeparator {
            row.addSubview(makeSeparator(frame: NSRect(x: 2, y: Self.rowHeight - 1, width: width - 2, height: 1)))
        }
        return row
    }

    // MARK: - Add Custom Shortcut Form

    private func showAddPage() {
        let width = min(460, sizeLimit.width)
        let height: CGFloat = 248
        applySize(NSSize(width: width, height: height))

        let heading = guideLabel("Своё сочетание", size: 16, weight: .semibold)
        heading.sizeToFit()
        let hh = ceil(heading.fittingSize.height)
        heading.frame = NSRect(x: 16, y: 14, width: width - 32, height: hh)
        view.addSubview(heading)

        for (index, pair) in [(titleField, "Название действия"), (keysField, "Клавиши")].enumerated() {
            let (field, caption) = pair
            let y = 48 + CGFloat(index) * 50
            let name = guideLabel(caption, size: 12, color: .secondaryLabelColor)
            name.frame = NSRect(x: 16, y: y, width: width - 32, height: 16)
            view.addSubview(name)
            field.frame = NSRect(x: 16, y: y + 19, width: width - 32, height: 24)
            field.cell?.usesSingleLineMode = true
            field.cell?.isScrollable = true
            if index == 0 { field.placeholderString = "Например, перейти к папке в Finder" }
            field.setAccessibilityLabel(caption)
            field.delegate = self
            view.addSubview(field)
        }

        view.addSubview(entryModeButton)
        updateEntryMode()

        // Group selector
        let groupY: CGFloat = 150
        let groupCaption = guideLabel("Группа", size: 12, color: .secondaryLabelColor)
        groupCaption.frame = NSRect(x: 16, y: groupY, width: width - 32, height: 16)
        view.addSubview(groupCaption)

        groupPopup.removeAllItems()
        for group in GuideGroup.allCases {
            groupPopup.addItem(withTitle: group.title)
            groupPopup.lastItem?.representedObject = group
        }
        let defaultGroup = selectedGroup ?? .custom
        if let idx = GuideGroup.allCases.firstIndex(of: defaultGroup) {
            groupPopup.selectItem(at: idx)
        }
        groupPopup.controlSize = .small
        groupPopup.frame = NSRect(x: 16, y: groupY + 19, width: width - 32, height: 24)
        groupPopup.setAccessibilityLabel("Группа сочетания")
        view.addSubview(groupPopup)

        addCommand.target = self
        addCommand.action = #selector(addCustom)
        addCommand.bezelStyle = .rounded
        addCommand.controlSize = .small
        addCommand.bezelColor = .controlAccentColor
        addCommand.keyEquivalent = "\r"
        addCommand.sizeToFit()
        addCommand.frame.origin = NSPoint(x: width - addCommand.frame.width - 16, y: height - addCommand.frame.height - 16)
        view.addSubview(addCommand)

        let cancel = button("Отмена", #selector(cancelAdding))
        cancel.frame.origin = NSPoint(x: addCommand.frame.minX - cancel.frame.width - 8,
                                      y: round(addCommand.frame.midY - cancel.frame.height / 2))
        view.addSubview(cancel)

        updateAddButton()
        view.window?.recalculateKeyViewLoop()
        titleField.nextKeyView = keysField
        view.window?.makeFirstResponder(titleField)
    }

    private func makeSeparator(frame: NSRect) -> NSView {
        let rule = NSView(frame: frame)
        rule.wantsLayer = true
        rule.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.09).cgColor
        return rule
    }

    // MARK: - Input & Key Recording

    private func updateAddButton() {
        addCommand.isEnabled = [titleField, keysField].allSatisfy {
            !$0.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    func controlTextDidChange(_ notification: Notification) {
        if page == .add {
            updateAddButton()
        } else if page == .settings, (notification.object as? NSSearchField) === searchField {
            searchQuery = searchField.stringValue
            refreshSettingsContent(targetScrollY: 0)
        }
    }

    @objc private func searchChanged(_ sender: NSSearchField) {
        guard page == .settings else { return }
        searchQuery = sender.stringValue
        refreshSettingsContent(targetScrollY: 0)
    }

    private func recordKeyPress(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard page == .add, recordsKeyPress, let editor = keysField.currentEditor() as? NSTextView,
              window.firstResponder === editor else { return false }
        let flags = event.modifierFlags.intersection([.control, .option, .shift, .command, .function])
        if event.keyCode == 48 && (flags.isEmpty || flags == .shift) { return false }
        if event.keyCode == 53 && flags.isEmpty { return false }
        if !event.isARepeat, let keys = GuideKeyPress.label(for: event) {
            editor.insertText(keys, replacementRange: NSRange(location: 0, length: (editor.string as NSString).length))
        }
        return true
    }

    private func updateEntryMode() {
        keysField.placeholderString = recordsKeyPress ? "Нажмите сочетание, например ⇧⌘G" : "Введите или вставьте сочетание"
        keysField.setAccessibilityHelp(keysField.placeholderString)
        entryModeButton.title = recordsKeyPress ? "Ввести текстом" : "Записать нажатием"
        entryModeButton.sizeToFit()
        entryModeButton.frame.origin = NSPoint(x: keysField.frame.maxX - entryModeButton.frame.width,
                                               y: keysField.frame.minY - entryModeButton.frame.height - 2)
    }

    // MARK: - Actions

    @objc private func switchEntryMode() {
        recordsKeyPress.toggle()
        updateEntryMode()
        view.window?.makeFirstResponder(keysField)
    }

    @objc private func configureList() {
        draft = settings
        selectedGroup = nil
        searchQuery = ""
        settingsScrollOffset = 0
        pendingScrollCommandId = nil
        page = .settings
        showPage()
    }

    @objc private func selectAllGroups() {
        selectedGroup = nil
        settingsScrollOffset = 0
        refreshSettingsContent(targetScrollY: 0)
    }

    @objc private func selectGroup(_ sender: NSButton) {
        guard GuideGroup.allCases.indices.contains(sender.tag) else { return }
        selectedGroup = GuideGroup.allCases[sender.tag]
        settingsScrollOffset = 0
        refreshSettingsContent(targetScrollY: 0)
    }

    @objc private func toggleCommand(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue else { return }
        if sender.state == .on { draft.hidden.remove(id) } else { draft.hidden.insert(id) }
        refreshSettingsContent(targetScrollY: settingsListScrollView?.contentView.bounds.minY ?? 0)
    }

    @objc private func toggleScopeSelection() {
        let scoped = scopedDraftCommands()
        guard !scoped.isEmpty else { return }
        let allChecked = scoped.allSatisfy { !draft.hidden.contains($0.id) }
        for cmd in scoped {
            if allChecked {
                draft.hidden.insert(cmd.id)
            } else {
                draft.hidden.remove(cmd.id)
            }
        }
        refreshSettingsContent(targetScrollY: settingsListScrollView?.contentView.bounds.minY ?? 0)
    }

    @objc private func removeCustomCommand(_ sender: NSButton) {
        guard let raw = sender.identifier?.rawValue, raw.hasPrefix("delete:") else { return }
        let id = String(raw.dropFirst("delete:".count))
        draft.removeCustom(id: id)
        refreshSettingsContent(targetScrollY: settingsListScrollView?.contentView.bounds.minY ?? 0)
    }

    @objc private func resetDefaults() {
        draft.resetToDefaults()
        refreshSettingsContent(targetScrollY: settingsListScrollView?.contentView.bounds.minY ?? 0)
    }

    @objc private func startAdding() {
        settingsScrollOffset = settingsListScrollView?.contentView.bounds.minY ?? 0
        page = .add
        recordsKeyPress = true
        titleField.stringValue = ""
        keysField.stringValue = ""
        showPage()
    }

    @objc private func cancelAdding() {
        page = .settings
        showPage()
    }

    @objc private func addCustom() {
        let title = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let keys = keysField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !keys.isEmpty else { return }
        let chosenGroup = (groupPopup.selectedItem?.representedObject as? GuideGroup) ?? .custom
        let newId = UUID().uuidString
        draft.custom.append(GuideCommand(id: newId, title: title, keys: keys, group: chosenGroup))
        if let active = selectedGroup, active != chosenGroup {
            selectedGroup = chosenGroup
        }
        searchQuery = ""
        pendingScrollCommandId = newId
        page = .settings
        showPage()
    }

    @objc private func finish() {
        do {
            try save(draft)
            settings = draft
            page = .list
            showPage()
        } catch {
            let alert = NSAlert(error: error)
            alert.messageText = "Не удалось сохранить памятку"
            if let window = view.window { alert.beginSheetModal(for: window) }
        }
    }

    @objc private func closeGuide() { dismiss() }
    override func cancelOperation(_ sender: Any?) { dismiss() }
}
