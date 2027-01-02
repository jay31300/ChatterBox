import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let instance = SingleInstance()
    private var model: AppModel?
    private var statusItem: StatusItemController?
    private var windows: WindowManager?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let folder = AppFolder.locate(), instance.claim(in: folder) else {
            instance.showOther()
            return NSApp.terminate(nil)
        }
        NSApp.mainMenu = MainMenu.make(target: self)

        let services: AppServices
        do {
            services = try AppServices(folder: folder)
        } catch {
            Alerts.damaged()
            return NSApp.terminate(nil)
        }
        let model = AppModel(services: services)
        let windows = WindowManager(model: model)
        model.openWindow = { [weak windows] in windows?.show($0) }
        model.updater = Updater(isBusy: { [weak model] in model?.pill.isIdle == false })
        self.model = model
        self.windows = windows
        statusItem = StatusItemController(model: model)
        Task {
            await model.start()
            if model.storeProblem != nil { await Alerts.offerStoreRepair(model) }
            if !model.unfinished.isEmpty { windows.show(.recovery) }
            if !model.flow.isComplete { windows.show(.setUp) }
            model.updater?.handle(arguments: CommandLine.arguments)
        }
    }

    /// Opening the app again while it is running.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        guard let model else { return true }
        if !hasVisibleWindows { model.openWindow(model.flow.isComplete ? .settings : .setUp) }
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model else { return .terminateNow }
        Task {
            await model.shutDown()
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    @objc func showSettings(_ sender: Any?) { model?.openWindow(.settings) }
    @objc func showHistory(_ sender: Any?) { model?.openWindow(.history) }
}
