import Foundation

enum CommonWords {
    static func set(_ words: String) -> Set<String> {
        Set(words.split(whereSeparator: { $0.isWhitespace }).map(String.init))
    }

    /// Words that are capitalised at the start of a sentence without being names. Also
    /// stops a dictionary entry such as "Will" recasing the ordinary word.
    static let ordinary = set("""
    a about above actually after again against ago all almost also although always am an and another any anyone anything
    are aren't around as ask at away back bad be because been before being below best better between big bill both
    bring but buy by call came can can't cannot cheers come coming could couldn't day did didn't do does doesn't
    doing don't done down during each early either else end enough even evening ever every everyone everything few
    find fine finally first for forget from get getting give go going gone good got grace great had hadn't has hasn't
    have haven't having he he'd he'll he's hello her here here's hers hey hi him his hope how how's however i i'd
    i'll i'm i've if in into is isn't it it'd it'll it's its just keep kind know last late later least left less let
    let's like likely little long look looking lot love made make many mark may maybe me mean meet meeting might mine
    more morning most move much must my myself need needs neither never new next nice night no nobody none nor not
    nothing now of off often ok okay on once one only or other our ours out over own page part past pat perhaps
    plan please pop put quick quite rather read ready real really right rose run said same say says see seem send
    sent set shall she she'd she'll she's should shouldn't show since so some someone something sometimes soon sorry
    start still stop such sue sure take talk tell than thank thanks that that's the their theirs them themselves then
    there there's these they they'd they'll they're they've thing things think this those though through till time
    to today together tomorrow tonight too try turn two um uh under unless until up us use very wait want was wasn't
    way we we'd we'll we're we've well went were weren't what what's whatever when when's where where's whether
    which while who who's whoever why will with within without won't work would wouldn't yeah year yes yesterday yet
    you you'd you'll you're you've your yours yourself
    """)
}
