// Exercise the actual menu, shelf controls, migration, wide grouped settings, alignment and popover on an isolated shelf.
import AppKit

@main
struct ShortcutGuideTests {
    static func main() throws {
        setbuf(stdout, nil)
        NSApplication.shared.setActivationPolicy(.accessory)
        let root = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func check(_ condition: Bool, _ message: String) {
            precondition(condition, message)
            print("PASS: " + message)
        }

        // 1. Verify catalog breadth & legacy v1 JSON migration before starting controller
        check(GuideCommand.catalog.count >= 65, "expanded catalog includes at least 65 everyday macOS shortcuts (\(GuideCommand.catalog.count))")
        check(GuideGroup.allCases.contains(.windows) && GuideGroup.allCases.contains(.documents),
              "catalog includes Windows & Spaces and Documents & Zoom groups")
        let legacyRoot = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: legacyRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: legacyRoot) }
        let legacyJSON = """
        {
          "showsButton": true,
          "hidden": ["copy", "new-folder", "find", "spotlight", "capture-screen", "capture-options"],
          "custom": [{ "id": "old-custom", "title": "Старое своё", "keys": "⌥⌘T" }]
        }
        """
        try Data(legacyJSON.utf8).write(to: legacyRoot.appendingPathComponent("shortcut-guide.json"))
        let migrated = try ShortcutGuideSettings.load(from: legacyRoot)
        let migratedIds = Set(migrated.visibleCommands.map(\.id))
        check(migrated.showsButton && migratedIds == ["paste", "undo", "switch-app", "rename", "quick-look", "capture-area", "old-custom"],
              "legacy v1 shortcut-guide.json preserves exact user choices without dumping newly added catalog commands")
        check(migrated.custom.first?.group == .custom, "legacy custom entry defaults to Мои сочетания group")

        // 2. Start isolated TrayController
        let c = try TrayController(root: root)
        defer { c.closeGuide(); c.panel.close() }
        c.dragObserver.onHover = nil
        c.dragObserver.onRelease = nil
        func toggleVisibility() {
            let item = c.guideMenuItem()
            NSApp.sendAction(item.action!, to: item.target, from: item)
        }
        func controls(_ root: NSView) -> [NSView] {
            [root] + root.subviews.flatMap(controls)
        }
        func panelControls() -> [NSView] { controls(c.guidePopover.contentViewController!.view) }
        func buttons() -> [NSButton] { panelControls().compactMap { $0 as? NSButton } }
        func click(_ title: String) {
            guard let button = buttons().first(where: { $0.title == title || $0.accessibilityLabel() == title }) else {
                fatalError("Missing button: " + title)
            }
            button.performClick(nil)
        }
        func labels() -> [String] {
            panelControls().compactMap { ($0 as? NSTextField)?.stringValue }
        }
        func wait(_ time: Double = 0.1) { RunLoop.main.run(until: Date(timeIntervalSinceNow: time)) }
        func key(_ characters: String, code: UInt16, modifiers: NSEvent.ModifierFlags = [], window: NSWindow? = nil) {
            let window = window ?? c.guidePopover.contentViewController!.view.window!
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                                         timestamp: ProcessInfo.processInfo.systemUptime,
                                         windowNumber: window.windowNumber, context: nil,
                                         characters: characters, charactersIgnoringModifiers: characters,
                                         isARepeat: false, keyCode: code)!
            NSApp.sendEvent(event)
        }
        func snapshot(_ name: String) throws {
            let guideView = c.guidePopover.contentViewController!.view
            guideView.layoutSubtreeIfNeeded()
            let bitmap = guideView.bitmapImageRepForCachingDisplay(in: guideView.bounds)!
            guideView.cacheDisplay(in: guideView.bounds, to: bitmap)
            let image = URL(fileURLWithPath: CommandLine.arguments[1]).appendingPathComponent(name)
            try bitmap.representation(using: .png, properties: [:])!.write(to: image)
        }
        func checkRowAlignment(_ context: String) {
            let pills = panelControls().compactMap { $0 as? ShortcutKeyPillView }
            check(!pills.isEmpty, "\(context): contains shortcut key pills (\(pills.count))")
            for pill in pills {
                let textMid = pill.textField.frame.midY
                let pillMid = pill.bounds.midY
                check(abs(textMid - pillMid) <= 1.0,
                      "\(context): key text '\(pill.textField.stringValue)' is vertically centered inside pill (Δ=\(abs(textMid - pillMid)))")
                guard let row = pill.superview else { continue }
                let siblingLeft = row.subviews.first { $0 !== pill && (($0 is NSButton && ($0 as? NSButton)?.identifier?.rawValue.hasPrefix("delete:") != true) || $0 is NSTextField) }
                if let siblingLeft {
                    let delta = abs(siblingLeft.frame.midY - pill.frame.midY)
                    check(delta <= 1.0, "\(context): row label/checkbox aligns horizontally with key pill (Δ=\(delta))")
                }
            }
        }

        check(c.view.guideButton.isHidden && c.guideMenuItem().state == .off, "guide is hidden on first launch")
        toggleVisibility()
        c.expand()
        wait(0.5)
        c.view.guideButton.performClick(nil)
        wait()
        check(c.guidePopover.isShown && labels().contains("Снять область экрана"), "Files opens straight to Mac shortcuts")
        check(labels().contains("ТЕКСТ И БУФЕР") && labels().contains("FINDER И ФАЙЛЫ"),
              "reading mode shows group headers")
        check(!panelControls().contains { ($0 as? NSTextField)?.isEditable == true }, "reading view has no input")
        let window = c.guidePopover.contentViewController!.view.window!
        check(window.frame.maxY <= c.panel.frame.minY + 6, "popover is below the shelf")
        try snapshot("shortcut-guide-preview.png")
        checkRowAlignment("Reading view")

        func checkPanelFit(_ page: String) {
            let view = c.guidePopover.contentViewController!.view
            let frame = view.window!.frame
            check(view.visibleRect.contains(view.bounds) && c.guidePopover.contentSize == view.bounds.size,
                  "\(page): window encloses the entire content (\(frame.width)×\(frame.height) pt)")
            check(frame.maxY <= c.panel.frame.minY + 1 && frame.minY >= c.geometry.screen.visibleFrame.minY,
                  "\(page): panel stays between shelf and Dock")
        }
        let initialWidth = window.frame.width
        checkPanelFit("Seven commands")
        c.isPinned = true
        c.dragObserver.onMouseDown?(NSPoint(x: window.frame.midX, y: window.frame.midY))
        check(c.isExpanded && c.guidePopover.isShown, "a click in the guide keeps its pinned parent open")
        c.isPinned = false
        c.scheduleCollapse(delay: 0)
        wait()
        check(c.isExpanded && c.guidePopover.isShown, "an unpinned shelf stays open to read the guide")

        // 3. Wide Settings (Variant A: Sidebar + Search + Group Filter)
        click("Настроить")
        wait()
        checkPanelFit("Wide Settings")
        check(window.frame.width >= min(660, c.geometry.previewFrame.width) && window.frame.width > initialWidth,
              "settings popover expands wider than reading popover (\(window.frame.width) pt vs \(initialWidth) pt)")
        checkRowAlignment("Wide Settings")
        try snapshot("shortcut-guide-settings-preview.png")

        // Filter by sidebar group: Окна и рабочие столы
        click("Окна и рабочие столы")
        wait()
        check(buttons().contains { $0.title == "Mission Control (все окна)" } && !buttons().contains { $0.title == "Скопировать" },
              "sidebar filters commands to the chosen group")

        // Toggle all in group
        click("Выбрать все здесь")
        wait()
        check(buttons().first { $0.title == "Mission Control (все окна)" }?.state == .on,
              "select all in group checks every command in the active group")

        // Return to all groups & test live search
        click("Все группы")
        wait()
        let search = panelControls().compactMap { $0 as? NSSearchField }.first!
        search.stringValue = "Корзин"
        search.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: search))
        wait()
        check(buttons().contains { $0.title == "Переместить в Корзину" } && !buttons().contains { $0.title == "Скопировать" },
              "search filters catalog by query")
        // Escape clears non-empty search without closing popover
        key("\u{1b}", code: 53)
        wait()
        check(c.guidePopover.isShown && search.stringValue.isEmpty && buttons().contains { $0.title == "Скопировать" },
              "Escape clears active search before dismissing")

        // Reset back to defaults (7) and test individual toggles + custom command creation
        click("По умолчанию")
        wait()
        click("Скопировать")
        click("Создать папку в Finder")
        click("＋ Добавить своё")
        wait()
        let fields = panelControls().compactMap { $0 as? NSTextField }.filter(\.isEditable)
        check(fields.count == 2 && buttons().first { $0.title == "Добавить" }?.isEnabled == false,
              "only the custom form has text inputs and blank entries cannot be saved")
        checkPanelFit("Add form")
        key("x", code: 7)
        check(fields[0].stringValue == "x", "typing in the focused popover reaches the command name")
        func checkSingleLine(_ field: NSTextField) {
            let editor = field.currentEditor() as! NSTextView
            for _ in 0..<90 { key("w", code: 13) }
            wait()
            check(field.stringValue.count == 91 && editor.visibleRect.minX > 0 && editor.visibleRect.minY == 0,
                  "long input scrolls horizontally in \(field.accessibilityLabel() ?? "field")")
            editor.moveToBeginningOfLine(nil)
            wait()
            check(editor.selectedRange().location == 0 && editor.visibleRect.minX == 0,
                  "beginning of line reveals the first character")
            editor.selectAll(nil)
            key("x", code: 7)
        }
        checkSingleLine(fields[0])
        key("\t", code: 48)
        key("G", code: 5, modifiers: [.shift, .command], window: c.panel)
        check(fields[1].stringValue == "⇧⌘G" && fields[0].stringValue == "x",
              "Shift Command G addressed to the parent shelf records in the focused popover field")
        window.makeFirstResponder(fields[0])
        let keysCenter = fields[1].convert(NSPoint(x: fields[1].bounds.midX, y: fields[1].bounds.midY), to: nil)
        func mouse(_ type: NSEvent.EventType) -> NSEvent {
            NSEvent.mouseEvent(with: type, location: keysCenter, modifierFlags: [],
                               timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                               context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
        }
        NSApp.postEvent(mouse(.leftMouseUp), atStart: true)
        window.sendEvent(mouse(.leftMouseDown))
        check(fields[1].currentEditor() === window.firstResponder, "clicking inside the keys field focuses its editor")
        key("v", code: 9, modifiers: .command)
        check(fields[1].stringValue == "⌘V", "another shortcut replaces the previous one, including an editing command")
        click("Ввести текстом")
        fields[1].stringValue = ""
        key("k", code: 40)
        check(fields[1].stringValue == "k" && fields[0].stringValue == "x", "Tab moves the next input into the keys field")
        checkSingleLine(fields[1])
        fields[0].stringValue = "  Перейти к папке в Finder  "
        click("Записать нажатием")
        key("G", code: 5, modifiers: [.shift, .command])
        check(buttons().first { $0.title == "Добавить" }?.isEnabled == true, "recording a chord enables Add")
        click("Добавить")
        wait()
        check(buttons().contains { $0.title == "Перейти к папке в Finder" && $0.state == .on }, "new personal entry is selected")
        click("Готово")
        wait()
        check(labels().contains("Перейти к папке в Finder") && labels().contains("⇧⌘G") && !labels().contains("Скопировать") &&
              labels().contains("Создать папку в Finder"), "Done returns to the chosen list with a trimmed personal entry")
        check(labels().contains("МОИ СОЧЕТАНИЯ"), "custom entry appears under Мои сочетания header in reading view")
        checkPanelFit("Eight commands")

        // 4. Test 2-column reading view & overflow scrolling
        click("Настроить")
        wait()
        // Select a second group to preview balanced 2-column reading view
        click("Окна и рабочие столы")
        click("Выбрать все здесь")
        click("Готово")
        wait()
        check(window.frame.width > initialWidth, "selecting >10 commands expands reading view to 2 columns (\(window.frame.width) pt)")
        checkPanelFit("Two-column reading view")
        try snapshot("shortcut-guide-2col-preview.png")
        checkRowAlignment("Two-column reading view")

        // Add many custom commands so even 2-column reading view overflows and scrolls
        click("Настроить")
        wait()
        click("Мои сочетания")
        let addedCount = Int(ceil(c.geometry.previewFrame.height / 16)) + 6
        for index in 1...addedCount {
            click("＋ Добавить своё")
            let inputs = panelControls().compactMap { $0 as? NSTextField }.filter(\.isEditable)
            inputs[0].stringValue = "Команда \(index)"
            inputs[1].stringValue = "⌘ K"
            inputs[1].delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: inputs[1]))
            click("Добавить")
        }
        checkPanelFit("Long catalog")
        let listScroll = panelControls().compactMap { $0 as? NSScrollView }.last!
        let lastBox = buttons().first { $0.title == "Команда \(addedCount)" }!
        let lastRectInDoc = lastBox.convert(lastBox.bounds, to: listScroll.documentView!)
        check(listScroll.documentVisibleRect.intersects(lastRectInDoc), "settings scroll to the newly added command")
        click("Готово")
        wait()
        checkPanelFit("Long guide")
        let cappedHeight = window.frame.height
        let scroll = panelControls().compactMap { $0 as? NSScrollView }.first!
        func wheel(_ delta: Int32) {
            let cg = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1,
                             wheel1: delta, wheel2: 0, wheel3: 0)!
            scroll.scrollWheel(with: NSEvent(cgEvent: cg)!)
            wait(0.2)
        }
        let lastRow = panelControls().compactMap { $0 as? NSTextField }.first { $0.stringValue == "Команда \(addedCount)" }!
        let lastRowInDoc = lastRow.convert(lastRow.bounds, to: scroll.documentView!)
        check(!scroll.documentVisibleRect.contains(lastRowInDoc), "last command starts below the reading viewport")
        wheel(-8000)
        check(scroll.documentVisibleRect.contains(lastRowInDoc), "scrolling down fully reveals the last command")
        wheel(8000)
        check(scroll.documentVisibleRect.minY == 0 && window.frame.height == cappedHeight,
              "scrolling up restores the first command without moving the panel")
        let saved = try ShortcutGuideSettings.load(from: root)
        check(saved == c.guideSettings && saved.showsButton && saved.custom.first?.keys == "⇧⌘G",
              "visibility and choices are saved in the shelf directory")

        // 5. Cancel & Escape preserve saved state; delete custom entry works
        click("Настроить")
        click("Скопировать")
        click("＋ Добавить своё")
        click("Отмена")
        check(buttons().first { $0.title == "Скопировать" }?.state == .on, "cancelling custom entry retains the current draft")
        key("\u{1b}", code: 53)
        check(!c.guidePopover.isShown && c.guideSettings == saved, "Escape dismisses without applying unfinished choices")

        c.view.screenshotsButton.performClick(nil)
        c.view.finishSectionTransition()
        c.view.guideButton.performClick(nil)
        wait()
        check(c.activeSection == .screenshots && c.guidePopover.isShown && labels().contains("Перейти к папке в Finder"),
              "Screenshots opens the same saved list")
        checkPanelFit("Reopened long guide")

        // Delete a custom command and verify removal persists
        click("Настроить")
        click("Мои сочетания")
        click("Удалить Команда 1")
        wait()
        check(!buttons().contains { $0.title == "Команда 1" }, "custom command can be removed in settings")
        click("Все группы")
        // Uncheck all visible commands via toggleScopeSelection (select all -> deselect all)
        click("Выбрать все здесь")
        click("Снять все здесь")
        click("Готово")
        wait()
        check(labels().contains("Выберите команды в «Настроить».") && c.guideSettings.visibleCommands.isEmpty,
              "an empty selection can be saved and still offers settings")

        click("Настроить")
        click("Перейти к папке в Finder")
        click("Готово")
        check(c.guideSettings.visibleCommands.map(\.title) == ["Перейти к папке в Finder"], "a hidden entry can be restored")
        toggleVisibility()
        check(!c.guidePopover.isShown && c.view.guideButton.isHidden && c.guideMenuItem().state == .off,
              "disabling the feature removes its panel and button")
        let reopened = try TrayController(root: root)
        defer { reopened.panel.close() }
        check(reopened.view.guideButton.isHidden && reopened.guideSettings.visibleCommands.map(\.title) == ["Перейти к папке в Finder"] &&
              !reopened.guideSettings.custom.contains { $0.title == "Команда 1" },
              "a fresh controller restores custom entries, deletions, choices and disabled state")
        print("Shortcut guide checks passed.")
    }
}
