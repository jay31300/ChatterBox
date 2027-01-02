import MockingJayCore
import Foundation

/// What kind of writing each app is for. Unknown apps get no special treatment.
public enum AppCategories {
    private static let exact: [String: AppCategory] = {
        let groups: [(AppCategory, [String])] = [
            (.email, [
                "com.apple.mail", "com.microsoft.Outlook", "com.readdle.SparkDesktop", "com.readdle.smartemail-Mac",
                "com.superhuman.electron", "com.mimestream.Mimestream", "it.bloop.airmail2", "com.canarymail.Mac",
            ]),
            (.workChat, [
                "com.tinyspeck.slackmacgap", "com.microsoft.teams", "com.microsoft.teams2", "us.zoom.xos",
                "com.webex.meetingmanager", "com.google.Chat",
            ]),
            (.personalChat, [
                "com.apple.MobileSMS", "net.whatsapp.WhatsApp", "org.telegram.desktop", "ru.keepcoder.Telegram",
                "org.whispersystems.signal-desktop", "com.hnc.Discord", "com.facebook.archon",
            ]),
            (.aiChat, [
                "com.openai.chat", "com.anthropic.claudefordesktop", "ai.perplexity.mac", "com.google.GeminiMacOS",
            ]),
            (.code, [
                "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.vscodium",
                "com.todesktop.230313mzl4w4u92", "com.exafunction.windsurf", "dev.zed.Zed", "com.sublimetext.4",
                "com.google.android.studio", "com.panic.Nova", "com.barebones.bbedit",
            ]),
            (.terminal, [
                "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
                "net.kovidgoyal.kitty", "org.alacritty", "io.alacritty", "com.github.wez.wezterm", "co.zeit.hyper",
            ]),
            (.document, [
                "com.apple.TextEdit", "com.apple.Notes", "com.apple.iWork.Pages", "com.apple.iWork.Keynote",
                "com.microsoft.Word", "com.microsoft.Powerpoint", "com.microsoft.onenote.mac", "notion.id",
                "md.obsidian", "net.shinyfrog.bear", "com.literatureandlatte.scrivener3", "com.ulyssesapp.mac",
            ]),
        ]
        var result: [String: AppCategory] = [:]
        for (category, bundleIDs) in groups {
            for bundleID in bundleIDs { result[bundleID.lowercased()] = category }
        }
        return result
    }()

    private static let prefixes: [(String, AppCategory)] = [("com.jetbrains.", .code)]

    /// Exact hosts only, so that a lookalike address is never taken for the real one.
    private static let sites: [String: AppCategory] = [
        "mail.google.com": .email, "outlook.live.com": .email, "outlook.office.com": .email,
        "outlook.office365.com": .email, "outlook.cloud.microsoft": .email, "mail.yahoo.com": .email,
        "mail.proton.me": .email, "app.fastmail.com": .email,
        "app.slack.com": .workChat, "teams.microsoft.com": .workChat, "teams.cloud.microsoft": .workChat,
        "chat.google.com": .workChat,
        "web.whatsapp.com": .personalChat, "web.telegram.org": .personalChat, "www.messenger.com": .personalChat,
        "teams.live.com": .personalChat, "discord.com": .personalChat,
        "claude.ai": .aiChat, "chatgpt.com": .aiChat, "gemini.google.com": .aiChat, "www.perplexity.ai": .aiChat,
        "docs.google.com": .document, "www.notion.so": .document,
    ]

    /// Nil for a site we do not know.
    static func category(forSite address: URL) -> AppCategory? {
        guard address.scheme?.lowercased() == "https", let host = address.host()?.lowercased() else { return nil }
        // Google Chat also lives inside Gmail.
        if host == "mail.google.com",
           address.path().hasPrefix("/chat") || address.fragment()?.hasPrefix("chat") == true { return .workChat }
        return sites[host]
    }

    public static func category(for bundleID: String) -> AppCategory {
        let key = bundleID.lowercased()
        if let category = exact[key] { return category }
        return prefixes.first { key.hasPrefix($0.0) }?.1 ?? .other
    }
}
