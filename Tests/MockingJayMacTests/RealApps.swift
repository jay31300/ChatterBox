import Testing

/// Tests that open other apps go inside this suite. They share the front window and the clipboard, so
/// they must run one after another, and `.serialized` reaches only suites that are nested in it.
@Suite(.serialized) enum RealApps {}
