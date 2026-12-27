import AppKit
import Combine
import NotchCore
import SwiftUI

extension ScreenShape {
    @MainActor
    init(_ screen: NSScreen) {
        self.init(frame: screen.frame, topInset: screen.safeAreaInsets.top,
                  leftWidth: screen.auxiliaryTopLeftArea?.width, rightWidth: screen.auxiliaryTopRightArea?.width)
    }
}

/// Keeps one notch per display and passes the modules' needs on to them.
@MainActor
public final class NotchCoordinator {
    private(set) var panels: [NotchPanelController] = []
    private let modules: [NotchModule]
    private let settings: NotchSettings
    private let openSettings: () -> Void
    private let screens: () -> [ScreenShape]
    private var shapes: [ScreenShape] = []
    private var subscriptions: Set<AnyCancellable> = []

    public convenience init(modules: [NotchModule], settings: NotchSettings, openSettings: @escaping () -> Void) {
        self.init(modules: modules, settings: settings, openSettings: openSettings,
                  screens: { NSScreen.screens.map { ScreenShape($0) } })
    }

    init(modules: [NotchModule], settings: NotchSettings, openSettings: @escaping () -> Void,
         screens: @escaping () -> [ScreenShape]) {
        self.modules = modules
        self.settings = settings
        self.openSettings = openSettings
        self.screens = screens
    }

    public func start() {
        guard subscriptions.isEmpty else { return }
        for module in modules {
            module.changes.sink { [weak self] in
                MainActor.assumeIsolated { self?.syncModules() }
            }.store(in: &subscriptions)
        }
        settings.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in
            MainActor.assumeIsolated { self?.syncSettings() }
        }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in MainActor.assumeIsolated { self?.syncScreens() } }
            .store(in: &subscriptions)
        syncScreens()
    }

    public func stop() {
        subscriptions.removeAll()
        panels.forEach { $0.close() }
        panels = []
        shapes = []
    }

    /// The built-in notch if there is one, or else the first display.
    static func displays(_ all: [ScreenShape], showsOnAll: Bool) -> [ScreenShape] {
        let ordered = all.filter { NotchLayout(screen: $0).hasNotch } + all.filter { !NotchLayout(screen: $0).hasNotch }
        // Mirrored displays share a frame; one notch is enough there.
        var unique: [ScreenShape] = []
        for shape in ordered where !unique.contains(where: { $0.frame == shape.frame }) { unique.append(shape) }
        return showsOnAll ? unique : Array(unique.prefix(1))
    }

    func syncScreens() {
        let wanted = Self.displays(screens(), showsOnAll: settings.showsOnAllDisplays)
        guard wanted != shapes else { return }
        shapes = wanted
        panels.forEach { $0.close() }
        panels = wanted.map { shape in
            NotchPanelController(shape: shape, timing: settings.timing, cards: modules.map { $0.makeCard() },
                                 makeMenu: { [weak self] in self?.makeMenu() ?? NSMenu() })
        }
        panels.forEach { $0.model.showsGlow = settings.showsGlow }
        syncModules()
        panels.forEach { $0.show() }
    }

    private func syncSettings() {
        for panel in panels {
            panel.setTiming(settings.timing)
            panel.model.showsGlow = settings.showsGlow
        }
        syncScreens()
    }

    private func syncModules() {
        let loudest = modules.max { $0.demand < $1.demand }
        for (index, panel) in panels.enumerated() {
            if let loudest { panel.model.peekSymbol = loudest.peekSymbol }
            panel.setDemand(loudest?.demand ?? .none, opensForAttention: index == 0)
        }
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        for item in modules.flatMap({ $0.makeMenuItems() }) { menu.addItem(ActionMenuItem(item)) }
        if !menu.items.isEmpty { menu.addItem(.separator()) }
        menu.addItem(ActionMenuItem(NotchMenuItem("설정…", action: { [openSettings] in openSettings() })))
        menu.addItem(ActionMenuItem(NotchMenuItem("\(AppIdentity.name) 끝내기", action: { NSApp.terminate(nil) })))
        return menu
    }
}

final class ActionMenuItem: NSMenuItem {
    private let run: @MainActor () -> Void

    init(_ item: NotchMenuItem) {
        run = item.action
        super.init(title: item.title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable) required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { MainActor.assumeIsolated { run() } }
}
