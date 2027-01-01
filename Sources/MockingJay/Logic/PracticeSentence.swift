/// What set-up asks people to say. It shows off a correction that whatever is tidying can really make.
enum PracticeSentence {
    static func words(hasModel: Bool) -> String {
        hasModel ? "Um, I’ll ask Sam, sorry, I mean Priya, to book the room for Thursday."
            : "Um, can we meet at two, actually three, on Thursday?"
    }
}
