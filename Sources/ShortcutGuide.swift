// Notch Tray — GPL-3.0.
import Foundation

enum GuideGroup: String, Codable, CaseIterable, Equatable {
    case text
    case windows
    case system
    case finder
    case screenshots
    case browser
    case documents
    case editing
    case custom

    var title: String {
        switch self {
        case .text: return "Текст и буфер"
        case .windows: return "Окна и рабочие столы"
        case .system: return "Система и Mac"
        case .finder: return "Finder и файлы"
        case .screenshots: return "Скриншоты и запись"
        case .browser: return "Браузер и вкладки"
        case .documents: return "Документы и масштаб"
        case .editing: return "Навигация по тексту"
        case .custom: return "Мои сочетания"
        }
    }

    var symbolName: String {
        switch self {
        case .text: return "doc.on.clipboard"
        case .windows: return "macwindow.on.rectangle"
        case .system: return "gearshape"
        case .finder: return "folder"
        case .screenshots: return "camera.viewfinder"
        case .browser: return "globe"
        case .documents: return "doc.text"
        case .editing: return "text.cursor"
        case .custom: return "star"
        }
    }
}

struct GuideCommand: Codable, Equatable {
    let id: String
    let title: String
    let keys: String
    let group: GuideGroup

    init(id: String, title: String, keys: String, group: GuideGroup = .custom) {
        self.id = id
        self.title = title
        self.keys = keys
        self.group = group
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, keys, group
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        keys = try container.decode(String.self, forKey: .keys)
        group = try container.decodeIfPresent(GuideGroup.self, forKey: .group) ?? .custom
    }

    static let defaultVisibleIds: Set<String> = [
        "copy", "paste", "undo", "switch-app", "rename", "quick-look", "capture-area"
    ]

    static let legacyV1Ids: Set<String> = [
        "copy", "paste", "undo", "switch-app", "rename", "quick-look",
        "capture-area", "new-folder", "find", "spotlight", "capture-screen", "capture-options"
    ]

    static let catalog: [GuideCommand] = [
        // Текст и буфер
        GuideCommand(id: "copy", title: "Скопировать", keys: "⌘ C", group: .text),
        GuideCommand(id: "cut", title: "Вырезать", keys: "⌘ X", group: .text),
        GuideCommand(id: "paste", title: "Вставить", keys: "⌘ V", group: .text),
        GuideCommand(id: "paste-plain", title: "Вставить без стиля", keys: "⌥ ⇧ ⌘ V", group: .text),
        GuideCommand(id: "undo", title: "Отменить действие", keys: "⌘ Z", group: .text),
        GuideCommand(id: "redo", title: "Повторить действие", keys: "⇧ ⌘ Z", group: .text),
        GuideCommand(id: "select-all", title: "Выделить всё", keys: "⌘ A", group: .text),
        GuideCommand(id: "find", title: "Найти в документе", keys: "⌘ F", group: .text),
        GuideCommand(id: "emoji", title: "Эмодзи и спецсимволы", keys: "⌃ ⌘ Пробел", group: .text),

        // Окна и рабочие столы
        GuideCommand(id: "switch-app", title: "Переключить приложение", keys: "⌘ Tab", group: .windows),
        GuideCommand(id: "switch-window", title: "Окна одного приложения", keys: "⌘ `", group: .windows),
        GuideCommand(id: "mission-control", title: "Mission Control (все окна)", keys: "⌃ ↑", group: .windows),
        GuideCommand(id: "app-expose", title: "Окна текущего приложения", keys: "⌃ ↓", group: .windows),
        GuideCommand(id: "switch-space", title: "Соседний рабочий стол", keys: "⌃ ← / →", group: .windows),
        GuideCommand(id: "fullscreen", title: "Полноэкранный режим", keys: "⌃ ⌘ F", group: .windows),
        GuideCommand(id: "minimize", title: "Свернуть окно в Dock", keys: "⌘ M", group: .windows),
        GuideCommand(id: "hide-app", title: "Скрыть приложение", keys: "⌘ H", group: .windows),
        GuideCommand(id: "hide-others", title: "Скрыть остальные окна", keys: "⌥ ⌘ H", group: .windows),
        GuideCommand(id: "close-window", title: "Закрыть окно", keys: "⌘ W", group: .windows),

        // Система и Mac
        GuideCommand(id: "spotlight", title: "Открыть Spotlight", keys: "⌘ Пробел", group: .system),
        GuideCommand(id: "input-source", title: "Переключить язык ввода", keys: "⌃ Пробел", group: .system),
        GuideCommand(id: "quit-app", title: "Завершить приложение", keys: "⌘ Q", group: .system),
        GuideCommand(id: "force-quit", title: "Принудительно завершить", keys: "⌥ ⌘ Esc", group: .system),
        GuideCommand(id: "lock-screen", title: "Заблокировать экран", keys: "⌃ ⌘ Q", group: .system),
        GuideCommand(id: "app-settings", title: "Настройки приложения", keys: "⌘ ,", group: .system),
        GuideCommand(id: "toggle-dock", title: "Скрыть или показать Dock", keys: "⌥ ⌘ D", group: .system),
        GuideCommand(id: "help-search", title: "Поиск команды в меню", keys: "⇧ ⌘ /", group: .system),

        // Finder и файлы
        GuideCommand(id: "quick-look", title: "Посмотреть файл в Finder", keys: "Пробел", group: .finder),
        GuideCommand(id: "rename", title: "Переименовать в Finder", keys: "Return", group: .finder),
        GuideCommand(id: "new-folder", title: "Создать папку в Finder", keys: "⇧ ⌘ N", group: .finder),
        GuideCommand(id: "go-folder", title: "Перейти к папке", keys: "⇧ ⌘ G", group: .finder),
        GuideCommand(id: "move-file", title: "Переместить скопированный файл", keys: "⌥ ⌘ V", group: .finder),
        GuideCommand(id: "move-trash", title: "Переместить в Корзину", keys: "⌘ ⌫", group: .finder),
        GuideCommand(id: "empty-trash", title: "Очистить Корзину", keys: "⇧ ⌘ ⌫", group: .finder),
        GuideCommand(id: "get-info", title: "Свойства файла", keys: "⌘ I", group: .finder),
        GuideCommand(id: "duplicate", title: "Дублировать файл", keys: "⌘ D", group: .finder),
        GuideCommand(id: "hidden-files", title: "Показать скрытые файлы", keys: "⇧ ⌘ .", group: .finder),
        GuideCommand(id: "downloads-folder", title: "Открыть папку «Загрузки»", keys: "⌥ ⌘ L", group: .finder),
        GuideCommand(id: "new-finder", title: "Новое окно Finder", keys: "⌘ N", group: .finder),

        // Скриншоты и запись
        GuideCommand(id: "capture-area", title: "Снять область экрана", keys: "⇧ ⌘ 4", group: .screenshots),
        GuideCommand(id: "capture-screen", title: "Снять весь экран", keys: "⇧ ⌘ 3", group: .screenshots),
        GuideCommand(id: "capture-window", title: "Снять отдельное окно", keys: "⇧ ⌘ 4 → Пробел", group: .screenshots),
        GuideCommand(id: "capture-options", title: "Открыть панель снимков экрана", keys: "⇧ ⌘ 5", group: .screenshots),
        GuideCommand(id: "capture-clipboard", title: "Снять область в буфер", keys: "⌃ ⇧ ⌘ 4", group: .screenshots),

        // Браузер и вкладки
        GuideCommand(id: "new-tab", title: "Новая вкладка", keys: "⌘ T", group: .browser),
        GuideCommand(id: "reopen-tab", title: "Вернуть закрытую вкладку", keys: "⇧ ⌘ T", group: .browser),
        GuideCommand(id: "address-bar", title: "Адресная строка", keys: "⌘ L", group: .browser),
        GuideCommand(id: "reload-page", title: "Обновить страницу", keys: "⌘ R", group: .browser),
        GuideCommand(id: "history-nav", title: "Назад / вперёд по истории", keys: "⌘ [ / ]", group: .browser),
        GuideCommand(id: "next-tab", title: "Следующая вкладка", keys: "⌃ Tab", group: .browser),
        GuideCommand(id: "prev-tab", title: "Предыдущая вкладка", keys: "⌃ ⇧ Tab", group: .browser),
        GuideCommand(id: "tab-number", title: "Перейти к вкладке 1–8", keys: "⌘ 1…8", group: .browser),
        GuideCommand(id: "bookmark-page", title: "Добавить в закладки", keys: "⌘ D", group: .browser),
        GuideCommand(id: "private-window", title: "Приватное окно", keys: "⇧ ⌘ N", group: .browser),

        // Документы и масштаб
        GuideCommand(id: "save-doc", title: "Сохранить документ", keys: "⌘ S", group: .documents),
        GuideCommand(id: "open-file", title: "Открыть файл", keys: "⌘ O", group: .documents),
        GuideCommand(id: "print-pdf", title: "Напечатать / сохранить PDF", keys: "⌘ P", group: .documents),
        GuideCommand(id: "zoom-in", title: "Увеличить масштаб", keys: "⌘ +", group: .documents),
        GuideCommand(id: "zoom-out", title: "Уменьшить масштаб", keys: "⌘ -", group: .documents),
        GuideCommand(id: "zoom-reset", title: "Обычный масштаб (100%)", keys: "⌘ 0", group: .documents),
        GuideCommand(id: "bold-text", title: "Жирный шрифт", keys: "⌘ B", group: .documents),
        GuideCommand(id: "italic-text", title: "Курсив", keys: "⌘ I", group: .documents),
        GuideCommand(id: "underline-text", title: "Подчёркнутый текст", keys: "⌘ U", group: .documents),
        GuideCommand(id: "insert-link", title: "Добавить ссылку", keys: "⌘ K", group: .documents),
        GuideCommand(id: "find-next", title: "Следующее совпадение", keys: "⌘ G", group: .documents),

        // Навигация по тексту
        GuideCommand(id: "line-ends", title: "В начало / конец строки", keys: "⌘ ← / →", group: .editing),
        GuideCommand(id: "word-jump", title: "По словам влево / вправо", keys: "⌥ ← / →", group: .editing),
        GuideCommand(id: "doc-ends", title: "В начало / конец документа", keys: "⌘ ↑ / ↓", group: .editing),
        GuideCommand(id: "delete-word", title: "Удалить слово слева", keys: "⌥ ⌫", group: .editing),
        GuideCommand(id: "delete-line", title: "Удалить до начала строки", keys: "⌘ ⌫", group: .editing),
        GuideCommand(id: "delete-forward", title: "Удалить символ справа", keys: "fn ⌫", group: .editing)
    ]

    static let catalogIds: Set<String> = Set(catalog.map(\.id))
    static let defaultHiddenIds: Set<String> = catalogIds.subtracting(defaultVisibleIds)
}

struct ShortcutGuideSettings: Codable, Equatable {
    var showsButton = false
    var hidden: Set<String> = GuideCommand.defaultHiddenIds
    var custom: [GuideCommand] = []
    var knownCatalogIds: Set<String> = GuideCommand.catalogIds

    var commands: [GuideCommand] { GuideCommand.catalog + custom }
    var visibleCommands: [GuideCommand] { commands.filter { !hidden.contains($0.id) } }

    func isCustom(_ id: String) -> Bool {
        custom.contains { $0.id == id }
    }

    func commands(in group: GuideGroup) -> [GuideCommand] {
        commands.filter { $0.group == group }
    }

    func visibleGroups() -> [(group: GuideGroup, commands: [GuideCommand])] {
        GuideGroup.allCases.compactMap { group in
            let items = visibleCommands.filter { $0.group == group }
            return items.isEmpty ? nil : (group, items)
        }
    }

    mutating func resetToDefaults() {
        hidden = GuideCommand.defaultHiddenIds
    }

    mutating func removeCustom(id: String) {
        custom.removeAll { $0.id == id }
        hidden.remove(id)
    }

    init() {}

    private enum CodingKeys: String, CodingKey {
        case showsButton, hidden, custom, knownCatalogIds
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        showsButton = try container.decodeIfPresent(Bool.self, forKey: .showsButton) ?? false
        var decodedHidden = try container.decodeIfPresent(Set<String>.self, forKey: .hidden) ?? GuideCommand.defaultHiddenIds
        custom = try container.decodeIfPresent([GuideCommand].self, forKey: .custom) ?? []
        let previouslyKnown = try container.decodeIfPresent(Set<String>.self, forKey: .knownCatalogIds) ?? GuideCommand.legacyV1Ids
        // Any newly added catalog command stays hidden by default for existing users so their curated guide is not flooded.
        let newlyAdded = GuideCommand.catalogIds.subtracting(previouslyKnown)
        decodedHidden.formUnion(newlyAdded)
        hidden = decodedHidden
        knownCatalogIds = GuideCommand.catalogIds
    }

    func save(to root: URL) throws {
        try JSONEncoder().encode(self).write(to: root.appendingPathComponent("shortcut-guide.json"), options: .atomic)
    }

    static func load(from root: URL) throws -> Self {
        let url = root.appendingPathComponent("shortcut-guide.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return Self() }
        return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }
}
