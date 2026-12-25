import AppKit
import ApplicationServices
import CoreGraphics

@MainActor
final class MenuBarExtrasController: NSObject {
    private final class MenuBarExtraProxy {
        let element: AXUIElement
        let position: CGPoint?
        let size: CGSize?

        init(_ extra: MenuBarExtra) {
            self.element = extra.element
            self.position = extra.position
            self.size = extra.size
        }
    }

    private struct MenuBarExtra {
        let title: String
        let element: AXUIElement
        let ownerPID: pid_t?
        let position: CGPoint?
        let size: CGSize?
        var image: NSImage?
    }

    private let menu = NSMenu()
    private weak var statusBar: StatusBarController?
    private var cachedExtras: [MenuBarExtra] = []

    func attach(to statusBar: StatusBarController) {
        self.statusBar = statusBar
    }

    func captureVisibleItems() {
        guard AXIsProcessTrusted() else {
            cachedExtras = []
            return
        }

        cachedExtras = menuBarExtras().map { extra in
            var extra = extra
            extra.image = statusItemImage(for: extra)
                ?? applicationImage(for: extra.ownerPID, title: extra.title)
            return extra
        }
    }

    func showMenu(relativeTo button: NSStatusBarButton?) {
        guard let button else {
            return
        }

        menu.removeAllItems()
        menu.autoenablesItems = false
        populateMenu()

        menu.popUp(
            positioning: nil,
            at: NSPoint(x: button.bounds.midX, y: button.bounds.minY),
            in: button
        )
    }

    @objc private func pressMenuBarExtra(_ sender: NSMenuItem) {
        guard let proxy = sender.representedObject as? MenuBarExtraProxy else {
            return
        }

        let wasCollapsed = statusBar?.isCollapsed == true
        if wasCollapsed {
            statusBar?.showSelectedItemsForInteraction()
        }

        DispatchQueue.main.async { [weak self, proxy] in
            guard let self else {
                return
            }

            self.activate(proxy)

            guard wasCollapsed else {
                return
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.statusBar?.restoreHiddenItems()
            }
        }
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func populateMenu() {
        let header = NSMenuItem(title: "Hidden menu-bar items", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())

        guard AXIsProcessTrusted() else {
            addAccessibilityAccessItem()
            return
        }

        let extras = cachedExtras.isEmpty
            ? menuBarExtras().map { extra in
                var extra = extra
                extra.image = applicationImage(for: extra.ownerPID, title: extra.title)
                return extra
            }
            : cachedExtras

        if extras.isEmpty {
            let emptyItem = NSMenuItem(
                title: "No hidden items found",
                action: nil,
                keyEquivalent: ""
            )
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
            return
        }

        for extra in extras {
            let item = NSMenuItem(
                title: extra.title,
                action: #selector(pressMenuBarExtra(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = MenuBarExtraProxy(extra)
            item.image = extra.image
            menu.addItem(item)
        }
    }

    private func addAccessibilityAccessItem() {
        let message = NSMenuItem(
            title: "Accessibility access is required",
            action: nil,
            keyEquivalent: ""
        )
        message.isEnabled = false
        menu.addItem(message)

        let settingsItem = NSMenuItem(
            title: "Open Accessibility Settings…",
            action: #selector(openAccessibilitySettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)
    }

    private func activate(_ proxy: MenuBarExtraProxy) {
        if let position = currentPosition(of: proxy.element) ?? proxy.position,
           let size = currentSize(of: proxy.element) ?? proxy.size,
           size.width > 0,
           size.height > 0 {
            let clickPosted = postClick(at: CGPoint(
                x: position.x + (size.width / 2),
                y: position.y + (size.height / 2)
            ))
            if clickPosted {
                return
            }
        }

        _ = AXUIElementPerformAction(proxy.element, kAXPressAction as CFString)
    }

    private func postClick(at point: CGPoint) -> Bool {
        guard let source = CGEventSource(stateID: .hidSystemState),
              let mouseDown = CGEvent(
                mouseEventSource: source,
                mouseType: .leftMouseDown,
                mouseCursorPosition: point,
                mouseButton: .left
              ),
              let mouseUp = CGEvent(
                mouseEventSource: source,
                mouseType: .leftMouseUp,
                mouseCursorPosition: point,
                mouseButton: .left
              ) else {
            return false
        }

        mouseDown.post(tap: .cghidEventTap)
        mouseUp.post(tap: .cghidEventTap)
        return true
    }

    private func menuBarExtras() -> [MenuBarExtra] {
        let roots = accessibilityRoots()
        var extras: [MenuBarExtra] = []
        var seen = Set<String>()

        for root in roots {
            for element in menuBarItemDescendants(of: root, depth: 4) {
                let title = stringAttribute(element, kAXTitleAttribute)
                    ?? stringAttribute(element, kAXDescriptionAttribute)
                    ?? "Menu-bar item"
                let ownerPID = ownerProcessID(of: element)

                if ownerPID == ProcessInfo.processInfo.processIdentifier {
                    continue
                }

                let position = pointAttribute(element, kAXPositionAttribute)
                let size = sizeAttribute(element, kAXSizeAttribute)
                let key = [
                    title,
                    ownerPID.map(String.init) ?? "unknown",
                    position.map { "\($0.x),\($0.y)" } ?? "unknown"
                ].joined(separator: "|")

                guard seen.insert(key).inserted else {
                    continue
                }

                extras.append(
                    MenuBarExtra(
                        title: title,
                        element: element,
                        ownerPID: ownerPID,
                        position: position,
                        size: size,
                        image: nil
                    )
                )
            }
        }

        return extras.sorted { lhs, rhs in
            switch (lhs.position, rhs.position) {
            case let (.some(left), .some(right)):
                return left.x > right.x
            default:
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }
        }
    }

    private func accessibilityRoots() -> [AXUIElement] {
        var roots: [AXUIElement] = []

        let systemWide = AXUIElementCreateSystemWide()
        if let root = elementAttribute(systemWide, kAXExtrasMenuBarAttribute) {
            roots.append(root)
        }

        let serviceBundleIdentifiers = [
            "com.apple.controlcenter",
            "com.apple.systemuiserver"
        ]

        for bundleIdentifier in serviceBundleIdentifiers {
            for application in NSRunningApplication.runningApplications(
                withBundleIdentifier: bundleIdentifier
            ) {
                let applicationElement = AXUIElementCreateApplication(application.processIdentifier)
                if let root = elementAttribute(applicationElement, kAXExtrasMenuBarAttribute) {
                    roots.append(root)
                }
            }
        }

        return roots
    }

    private func menuBarItemDescendants(of element: AXUIElement, depth: Int) -> [AXUIElement] {
        guard depth >= 0 else {
            return []
        }

        let children = (attribute(element, kAXChildrenAttribute) as? [AXUIElement]) ?? []
        var descendants: [AXUIElement] = []

        for child in children {
            if stringAttribute(child, kAXRoleAttribute) == kAXMenuBarItemRole {
                descendants.append(child)
            }

            descendants.append(contentsOf: menuBarItemDescendants(of: child, depth: depth - 1))
        }

        return descendants
    }

    private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }

        return value
    }

    private func stringAttribute(_ element: AXUIElement, _ name: String) -> String? {
        attribute(element, name) as? String
    }

    private func elementAttribute(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = attribute(element, name),
              CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }

        return (value as! AXUIElement)
    }

    private func pointAttribute(_ element: AXUIElement, _ name: String) -> CGPoint? {
        guard let value = attribute(element, name),
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = value as! AXValue
        var point = CGPoint.zero
        guard AXValueGetType(axValue) == .cgPoint,
              AXValueGetValue(axValue, .cgPoint, &point) else {
            return nil
        }

        return point
    }

    private func sizeAttribute(_ element: AXUIElement, _ name: String) -> CGSize? {
        guard let value = attribute(element, name),
              CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }

        let axValue = value as! AXValue
        var size = CGSize.zero
        guard AXValueGetType(axValue) == .cgSize,
              AXValueGetValue(axValue, .cgSize, &size) else {
            return nil
        }

        return size
    }

    private func currentPosition(of element: AXUIElement) -> CGPoint? {
        pointAttribute(element, kAXPositionAttribute)
    }

    private func currentSize(of element: AXUIElement) -> CGSize? {
        sizeAttribute(element, kAXSizeAttribute)
    }

    private func ownerProcessID(of element: AXUIElement) -> pid_t? {
        var processID: pid_t = 0
        guard AXUIElementGetPid(element, &processID) == .success else {
            return nil
        }

        return processID
    }

    private func statusItemImage(for extra: MenuBarExtra) -> NSImage? {
        guard let position = extra.position,
              let size = extra.size,
              size.width > 0,
              size.height > 0,
              let cgImage = CGWindowListCreateImage(
                CGRect(origin: position, size: size),
                .optionOnScreenOnly,
                kCGNullWindowID,
                [.bestResolution, .boundsIgnoreFraming]
              ) else {
            return nil
        }

        let image = NSImage(
            cgImage: cgImage,
            size: NSSize(width: min(size.width, 18), height: min(size.height, 18))
        )
        image.isTemplate = false
        return image
    }

    private func applicationImage(for processID: pid_t?, title: String) -> NSImage? {
        if let processID,
           let applicationIcon = NSRunningApplication(processIdentifier: processID)?.icon,
           let icon = applicationIcon.copy() as? NSImage {
            icon.size = NSSize(width: 16, height: 16)
            return icon
        }

        let normalizedTitle = title.lowercased()
        let symbolName: String
        if normalizedTitle.contains("wifi") {
            symbolName = "wifi"
        } else if normalizedTitle.contains("bluetooth") {
            symbolName = "bluetooth"
        } else if normalizedTitle.contains("battery") {
            symbolName = "battery.100"
        } else if normalizedTitle.contains("volume") || normalizedTitle.contains("sound") {
            symbolName = "speaker.wave.2.fill"
        } else if normalizedTitle.contains("clock") || normalizedTitle.contains("time") {
            symbolName = "clock"
        } else {
            symbolName = "menubar.rectangle"
        }

        return NSImage(
            systemSymbolName: symbolName,
            accessibilityDescription: title
        )
    }
}
