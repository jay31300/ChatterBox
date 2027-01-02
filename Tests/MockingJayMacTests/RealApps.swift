import Testing

/// Real apps share one front window and one clipboard, so only one of these suites runs at a time.
@Suite(.serialized) enum RealApps {}
