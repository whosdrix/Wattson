import Foundation

/// Owns every module manager. Each module gets the shared `PowerSourceObserver`.
@Observable
final class AppModel {
    static let shared = AppModel()

    let power = PowerSourceObserver()
    let loginItem = LoginItem()
    let keepAwake: KeepAwakeController
    let screen = ScreenManager()
    let battery: BatteryManager

    private init() {
        keepAwake = KeepAwakeController(power: power)
        battery = BatteryManager(power: power)
    }

    func start() {
        keepAwake.start()
        screen.start()
        battery.start()
    }
}
