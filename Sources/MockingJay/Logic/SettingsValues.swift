import MockingJayStore

extension AppSettings {
    /// The same choice as one number, for a menu. Zero is "never".
    var audioDays: Int {
        get {
            if case .days(let days) = audioRetention { return days }
            return 0
        }
        set { audioRetention = newValue > 0 ? .days(newValue) : .never }
    }
}
