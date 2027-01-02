import AppKit
import MockingJayCore
import Foundation
import Testing
@testable import MockingJayMac

@Suite struct OverrideTests {
    @Test func pastesUnlessToldOtherwise() {
        let rules = InsertionOverrides(user: ["a": .typedUnicode, "b": .pasteMenuItem])
        #expect(rules.method(for: "other", control: .full) == .paste)
        #expect(rules.method(for: "a", control: .full) == .typedUnicode)
        #expect(rules.method(for: "b", control: .full) == .pasteMenuItem)
    }

    @Test func neverPostsKeysWithLimitedControl() {
        let rules = InsertionOverrides(user: ["a": .typedUnicode, "b": .pasteMenuItem, "c": .paste])
        for app in ["a", "b", "c", "other"] {
            #expect([.accessibility, .pasteMenuItem].contains(rules.method(for: app, control: .chosenAppsOnly)))
        }
    }
}

@Suite struct InsertionGuardTests {
    private let target = InsertionTarget(bundleID: "app", appName: "App", processID: 7, elementID: "x")

    private func changed(_ change: (inout InsertionTarget) -> Void) -> InsertionTarget {
        var copy = target
        change(&copy)
        return copy
    }

    @Test func allowsTheSameField() {
        #expect(InsertionGuard.refusal(expected: target, current: target) == nil)
        // An app that cannot name its field is not treated as having changed.
        #expect(InsertionGuard.refusal(expected: target, current: changed { $0.elementID = nil }) == nil)
    }

    @Test func refusesAnythingElse() {
        #expect(InsertionGuard.refusal(expected: target, current: nil) == .focusChanged)
        #expect(InsertionGuard.refusal(expected: target, current: changed { $0.processID = 8 }) == .focusChanged)
        #expect(InsertionGuard.refusal(expected: target, current: changed { $0.elementID = "y" }) == .focusChanged)
        #expect(InsertionGuard.refusal(expected: target, current: changed { $0.isSecureField = true }) == .secureField)
        #expect(InsertionGuard.refusal(expected: target, current: changed { $0.hasTextField = false }) == .noTextField)
    }
}

@Suite struct FieldRuleTests {
    @Test func finderNeedsARealTextField() {
        #expect(!FieldRules.acceptsText(role: "AXList", canSetSelectedText: false, bundleID: "com.apple.finder"))
        #expect(!FieldRules.acceptsText(role: nil, canSetSelectedText: false, bundleID: "com.apple.finder"))
        #expect(FieldRules.acceptsText(role: "AXTextField", canSetSelectedText: true, bundleID: "com.apple.finder"))
    }

    @Test func unfamiliarRolesAreGivenTheBenefitOfTheDoubt() {
        #expect(FieldRules.acceptsText(role: nil, canSetSelectedText: false, bundleID: "app"))
        #expect(FieldRules.acceptsText(role: "AXWebArea", canSetSelectedText: false, bundleID: "app"))
        #expect(!FieldRules.acceptsText(role: "AXButton", canSetSelectedText: false, bundleID: "app"))
    }

    @Test func secureInputOnlyMattersWhenTheFieldIsUnknown() {
        #expect(FieldRules.isSecure(subrole: "AXSecureTextField", fieldWasRead: true, secureInputOn: false, category: .other))
        #expect(FieldRules.isSecure(subrole: nil, fieldWasRead: false, secureInputOn: true, category: .other))
        #expect(!FieldRules.isSecure(subrole: nil, fieldWasRead: false, secureInputOn: true, category: .terminal))
        #expect(!FieldRules.isSecure(subrole: nil, fieldWasRead: true, secureInputOn: true, category: .other))
    }
}

@Suite struct TypedTextTests {
    @Test func splitsIntoShortPiecesWithoutBreakingEmoji() {
        let text = String(repeating: "a", count: 19) + "😀" + String(repeating: "b", count: 30)
        let pieces = TypedText.pieces(of: text)
        #expect(pieces.joined() == text)
        #expect(pieces.allSatisfy { $0.utf16.count <= TypedText.maximumUnits })
    }

    @Test func neverTypesALineBreak() {
        #expect(TypedText.pieces(of: "one\ntwo\r\nthree").joined() == "one two three")
        #expect(TypedText.pieces(of: "a\tb") == ["a", "\t", "b"])
        #expect(TypedText.pieces(of: "").isEmpty)
    }
}

@Suite struct CategoryTests {
    @Test func knowsCommonApps() {
        #expect(AppCategories.category(for: "com.apple.mail") == .email)
        #expect(AppCategories.category(for: "com.tinyspeck.slackmacgap") == .workChat)
        #expect(AppCategories.category(for: "com.apple.MobileSMS") == .personalChat)
        #expect(AppCategories.category(for: "com.anthropic.claudefordesktop") == .aiChat)
        #expect(AppCategories.category(for: "COM.Microsoft.vscode") == .code)
        #expect(AppCategories.category(for: "com.jetbrains.intellij") == .code)
        #expect(AppCategories.category(for: "com.apple.Terminal") == .terminal)
        #expect(AppCategories.category(for: "com.apple.TextEdit") == .document)
        #expect(AppCategories.category(for: "com.example.unknown") == .other)
    }
}

/// Uses a private clipboard, so running the tests never touches the real one.
@MainActor @Suite struct ClipboardTests {
    private func withPasteboard(_ body: (NSPasteboard) -> Void) {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("mockingjay.tests.\(UUID().uuidString)"))
        body(pasteboard)
        pasteboard.releaseGlobally()
    }

    private func put(_ text: String, on pasteboard: NSPasteboard) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    @Test func noticesWhenTheTextIsRead() {
        withPasteboard { pasteboard in
            let transaction = ClipboardTransaction(pasteboard: pasteboard, text: "dictated")
            #expect(transaction.publish())
            #expect(transaction.ownsClipboard)
            #expect(transaction.readAt == nil)
            #expect(pasteboard.string(forType: .string) == "dictated")
            #expect(transaction.readAt != nil)
            #expect(transaction.ownsClipboard)
        }
    }

    @Test func putsTheOldContentsBack() {
        withPasteboard { pasteboard in
            put("before", on: pasteboard)
            let transaction = ClipboardTransaction(pasteboard: pasteboard, text: "dictated")
            #expect(transaction.publish())
            #expect(transaction.restore(ClipboardSnapshot(items: [[
                .init(type: NSPasteboard.PasteboardType.string.rawValue, data: Data("before".utf8)),
            ]])))
            #expect(pasteboard.string(forType: .string) == "before")
            #expect(!transaction.ownsClipboard)
        }
    }

    @Test func keepsAnythingCopiedMeanwhile() {
        withPasteboard { pasteboard in
            let transaction = ClipboardTransaction(pasteboard: pasteboard, text: "dictated")
            #expect(transaction.publish())
            put("newer", on: pasteboard)
            #expect(!transaction.ownsClipboard)
            #expect(!transaction.restore(ClipboardSnapshot()))
            transaction.leaveText()
            #expect(pasteboard.string(forType: .string) == "newer")
        }
    }

    @Test func leavesUnreadTextForPastingByHand() {
        withPasteboard { pasteboard in
            let transaction = ClipboardTransaction(pasteboard: pasteboard, text: "dictated")
            #expect(transaction.publish())
            transaction.leaveText()
            #expect(!transaction.ownsClipboard)
            #expect(pasteboard.string(forType: .string) == "dictated")
            #expect(transaction.readAt == nil)
        }
    }

    @Test func marksTextAsTransient() {
        withPasteboard { pasteboard in
            ClipboardTransaction.copy("dictated", to: pasteboard)
            #expect(pasteboard.types?.contains(ClipboardTransaction.transientType) == true)
        }
    }

    @Test func copiesEveryTypeOfEveryItem() {
        withPasteboard { pasteboard in
            put("before", on: pasteboard)
            // Nil if this Mac is set to ask before apps read the clipboard.
            guard let snapshot = ClipboardSnapshot.capture(from: pasteboard) else { return }
            #expect(snapshot.items.count == 1)
            put("something else", on: pasteboard)
            snapshot.write(to: pasteboard)
            #expect(pasteboard.string(forType: .string) == "before")
            #expect(ClipboardSnapshot.capture(from: pasteboard, limit: 2) == nil)
            #expect(ClipboardSnapshot.capture(from: pasteboard, time: .zero) == nil)
        }
    }

    @Test func dropsWhatIsTooBigAndKeepsTheRest() {
        withPasteboard { pasteboard in
            let item = NSPasteboardItem()
            item.setData(Data(count: 5_000), forType: NSPasteboard.PasteboardType("com.example.big"))
            item.setData(Data(count: 10), forType: NSPasteboard.PasteboardType("com.example.small"))
            pasteboard.clearContents()
            pasteboard.writeObjects([item])
            guard let snapshot = ClipboardSnapshot.capture(from: pasteboard, limit: 100) else { return }
            #expect(snapshot.items.first?.map(\.type) == ["com.example.small"])
        }
    }

    @Test func quittingWithNoPasteRunningLeavesTheClipboardAlone() {
        withPasteboard { pasteboard in
            let inserter = PasteInserter(context: AppContext(), pasteboard: pasteboard)
            put("before", on: pasteboard)
            inserter.settleNow()
            #expect(pasteboard.string(forType: .string) == "before")
        }
    }
}
