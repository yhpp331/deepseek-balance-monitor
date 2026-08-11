import AppKit
import UserNotifications

// ========== 配置 ==========
let refreshInterval: TimeInterval = 30 * 60   // 30 分钟
let defaultThreshold: Double = 10.0

/// API Key 存储位置：~/Library/Application Support/DeepSeekBalance/apikey.txt
private var apiKeyPath: String {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        .appendingPathComponent("DeepSeekBalance/apikey.txt").path
}

// ========== 数据模型 ==========
struct BalanceInfo: Decodable {
    let currency: String
    let totalBalance: String
    let grantedBalance: String
    let toppedUpBalance: String
}

struct BalanceResponse: Decodable {
    let isAvailable: Bool
    let balanceInfos: [BalanceInfo]
}

// ========== App 主体 ==========
final class AppDelegate: NSObject, NSApplicationDelegate {

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private var timer: Timer?

    private var currentInfo: BalanceInfo?
    private var lastRefresh: Date?
    private var lastError: String?
    private var wasBelowThreshold = false
    private var firstRefreshDone = false

    private var threshold: Double {
        get { UserDefaults.standard.object(forKey: "threshold") as? Double ?? defaultThreshold }
        set { UserDefaults.standard.set(newValue, forKey: "threshold") }
    }

    private let thresholdOptions: [Double] = [5, 10, 20, 50]

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    // MARK: - 生命周期

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)   // 无 Dock 图标
        statusItem.button?.toolTip = "DeepSeek 余额"

        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }

        rebuildMenu()
        refresh()

        let t = Timer.scheduledTimer(withTimeInterval: refreshInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        t.tolerance = 60
        timer = t
    }

    // MARK: - 数据

    private func apiKey() -> String? {
        guard let content = try? String(contentsOfFile: apiKeyPath, encoding: .utf8) else { return nil }
        for line in content.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") || trimmed.isEmpty { continue }
            return trimmed
        }
        return nil
    }

    func refresh() {
        guard let key = apiKey(), !key.isEmpty else {
            lastError = "未找到 API Key，请检查 apikey.txt"
            lastRefresh = Date()
            updateUI()
            return
        }

        var request = URLRequest(url: URL(string: "https://api.deepseek.com/user/balance")!)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 15

        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let error = error {
                    self.lastError = "网络错误: \(error.localizedDescription)"
                } else if let data = data,
                          let resp = try? self.decoder.decode(BalanceResponse.self, from: data),
                          let first = resp.balanceInfos.first,
                          let total = Double(first.totalBalance) {
                    self.currentInfo = first
                    self.lastError = nil
                    self.maybeNotify(total: total)
                } else {
                    self.lastError = "接口返回异常"
                }
                self.lastRefresh = Date()
                self.updateUI()
            }
        }.resume()
    }

    private func maybeNotify(total: Double) {
        let below = total < threshold
        if firstRefreshDone && below && !wasBelowThreshold {
            let content = UNMutableNotificationContent()
            content.title = "DeepSeek 余额不足"
            content.body = String(format: "当前余额 ¥%.2f，已低于阈值 ¥%.0f", total, threshold)
            content.sound = .default
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            )
        }
        firstRefreshDone = true
        wasBelowThreshold = below
    }

    // MARK: - UI

    private func updateUI() {
        guard let button = statusItem.button else { return }

        if let info = currentInfo, let total = Double(info.totalBalance) {
            let isLow = total < threshold
            button.attributedTitle = NSAttributedString(
                string: String(format: "¥%.2f", total),
                attributes: titleAttrs(color: isLow ? .systemRed : .labelColor)
            )
        } else {
            button.attributedTitle = NSAttributedString(
                string: lastError != nil ? "¥--" : "¥…",
                attributes: titleAttrs(color: .systemOrange)
            )
        }
        rebuildMenu()
    }

    private func titleAttrs(color: NSColor) -> [NSAttributedString.Key: Any] {
        [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: color
        ]
    }

    private func rebuildMenu() {
        menu.removeAllItems()
        menu.autoenablesItems = false

        // 余额明细
        if let info = currentInfo {
            let total = Double(info.totalBalance) ?? 0
            let granted = Double(info.grantedBalance) ?? 0
            let topped = Double(info.toppedUpBalance) ?? 0
            menu.addItem(disabledItem(String(format: "总余额:  ¥%.2f", total)))
            menu.addItem(disabledItem(String(format: "赠送余额: ¥%.2f", granted)))
            menu.addItem(disabledItem(String(format: "充值余额: ¥%.2f", topped)))
        } else {
            menu.addItem(disabledItem("总余额: --"))
        }

        if let lastError = lastError {
            let item = disabledItem("⚠️ \(lastError)")
            item.attributedTitle = NSAttributedString(string: "⚠️ \(lastError)", attributes: [
                .foregroundColor: NSColor.systemRed
            ])
            menu.addItem(item)
        }

        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm:ss"
        let timeStr = lastRefresh.map { fmt.string(from: $0) } ?? "--"
        menu.addItem(disabledItem("上次刷新: \(timeStr)"))

        if let masked = maskedKey() {
            menu.addItem(disabledItem("API Key: \(masked)"))
        }

        menu.addItem(.separator())

        let editKeyItem = NSMenuItem(title: "修改 API Key…", action: #selector(editApiKey), keyEquivalent: "k")
        editKeyItem.target = self
        menu.addItem(editKeyItem)

        let refreshItem = NSMenuItem(title: "立即刷新", action: #selector(refreshNow), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        // 阈值子菜单
        let thresholdItem = NSMenuItem(title: "低余额阈值", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for v in thresholdOptions {
            let item = NSMenuItem(
                title: String(format: "¥%.0f", v),
                action: #selector(setThreshold(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = v
            item.state = (v == threshold) ? .on : .off
            sub.addItem(item)
        }
        thresholdItem.submenu = sub
        menu.addItem(thresholdItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func disabledItem(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    // MARK: - Actions

    @objc private func refreshNow() {
        refresh()
    }

    @objc private func editApiKey() {
        let alert = NSAlert()
        alert.messageText = "修改 DeepSeek API Key"
        alert.informativeText = "粘贴新的 API Key（sk- 开头），保存后立即刷新余额。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 380, height: 24))
        field.placeholderString = "sk-..."
        field.stringValue = apiKey() ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: "保存并刷新")
        alert.addButton(withTitle: "取消")
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn {
            let newKey = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !newKey.isEmpty else { return }
            writeKeyToFile(newKey)
            refresh()
        }
    }

    private func maskedKey() -> String? {
        guard let key = apiKey(), key.count > 10 else { return nil }
        return "\(key.prefix(6))…\(key.suffix(4))"
    }

    private func writeKeyToFile(_ key: String) {
        let fm = FileManager.default
        let dirURL = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("DeepSeekBalance", isDirectory: true)
        try? fm.createDirectory(at: dirURL, withIntermediateDirectories: true)
        let content = "# DeepSeek API Key（可在菜单栏「修改 API Key」中更改）\n" + key + "\n"
        try? content.write(toFile: apiKeyPath, atomically: true, encoding: .utf8)
    }

    @objc private func setThreshold(_ sender: NSMenuItem) {
        if let v = sender.representedObject as? Double {
            threshold = v
        }
        rebuildMenu()
        updateUI()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

// ========== 入口 ==========
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
