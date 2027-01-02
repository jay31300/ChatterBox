import MockingJayCore
import SwiftUI

/// A writing style for each kind of app.
struct StyleSettings: View {
    @Binding var preferences: AppPreferences

    var body: some View {
        Section("Style for each app") {
            ForEach(AppStyles.choices, id: \.self) { category in
                Picker(Self.name(category), selection: $preferences.styles[category]) {
                    Text("Formal").tag(WritingStyle.formal)
                    Text("Standard").tag(WritingStyle.standard)
                    Text("Casual").tag(WritingStyle.casual)
                }
            }
            Hint("Formal finishes every sentence. In email it also puts the greeting and sign-off on their own lines. "
                + "Casual leaves off the last full stop. Standard changes nothing more. Your words always stay the same, "
                + "and code editors and terminals are left alone.")
            Toggle("Recognise websites such as Gmail", isOn: $preferences.recognisesSites)
            Hint("MockingJay asks your browser which site is open when it inserts text. The address is checked on this "
                + "Mac and never saved or sent.")
        }
    }

    private static func name(_ category: AppCategory) -> String {
        switch category {
        case .email: "Email"
        case .workChat: "Work chat"
        case .personalChat: "Personal messages"
        case .aiChat: "AI chat"
        case .document: "Notes and documents"
        case .code, .terminal, .other: "Everything else"
        }
    }
}
