import Foundation
import Testing
@testable import MockingJayCore

/// Not a unit test. Takes the raw model answers from `eval/run_cleanup.py` and writes what the app would
/// really insert, after the rules, the output check and the house style, so `eval/score.py` can score that.
/// Run with CB_EVAL_DIR set to a folder holding the raw `.jsonl` files.
private let folder = ProcessInfo.processInfo.environment["CB_EVAL_DIR"]

@Suite(.enabled(if: folder != nil)) struct EvalPipelineTests {
    private struct Case: Decodable {
        var id: String, raw: String, app_category: String, vocabulary: [String]
    }

    @Test func writeWhatTheAppWouldInsert() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        func lines(_ url: URL) throws -> [Data] {
            try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { Data($0.utf8) }
        }
        let cases = try lines(root.appendingPathComponent("eval/cases/public/cleanup.jsonl"))
            .map { try JSONDecoder().decode(Case.self, from: $0) }
        let byID = Dictionary(uniqueKeysWithValues: cases.map { ($0.id, $0) })
        let input = URL(fileURLWithPath: try #require(folder))
        let output = input.appendingPathComponent("final")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let pipeline = StandardTextPipeline()

        // Exactly what the app would send, so the models are tested on that and not on a copy of it.
        let prompts = try cases.map { item -> String in
            let context = TextContext(vocabulary: item.vocabulary,
                                      appCategory: AppCategory(rawValue: item.app_category) ?? .other, level: .light)
            let text = pipeline.applyRules(item.raw, context: context)
            let prompt = try #require(CleanupPrompt.build(transcript: text, vocabulary: item.vocabulary,
                                                          appCategory: context.appCategory, level: .light))
            let messages = [["role": "system", "content": prompt.system]]
                + prompt.messages.map { ["role": $0.role.rawValue, "content": $0.content] }
            return String(decoding: try JSONSerialization.data(
                withJSONObject: ["id": item.id, "text": text, "messages": messages] as [String: Any],
                options: .sortedKeys), as: UTF8.self)
        }
        try prompts.joined(separator: "\n").write(
            to: output.appendingPathComponent("prompts.json"), atomically: true, encoding: .utf8)

        for file in try FileManager.default.contentsOfDirectory(at: input, includingPropertiesForKeys: nil)
        where file.pathExtension == "jsonl" {
            var results: [String] = []
            var reasons: [String: Int] = [:]
            for line in try lines(file) {
                guard var answer = try JSONSerialization.jsonObject(with: line) as? [String: Any],
                      let id = answer["id"] as? String, let text = answer["output"] as? String,
                      let item = byID[id] else { continue }
                let context = TextContext(vocabulary: item.vocabulary,
                                          appCategory: AppCategory(rawValue: item.app_category) ?? .other, level: .light)
                let rules = pipeline.applyRules(item.raw, context: context)
                let final: String
                if pipeline.shouldSkipCleanup(rules, context: context) {
                    final = rules
                    reasons["skipped", default: 0] += 1
                } else {
                    switch pipeline.accept(candidate: text, for: rules, context: context) {
                    case .accepted: final = pipeline.polish(text, from: rules, context: context)
                    case .rejected(let reason):
                        final = rules
                        reasons[reason, default: 0] += 1
                    }
                }
                answer["output"] = final
                results.append(String(decoding: try JSONSerialization.data(withJSONObject: answer, options: .sortedKeys),
                                      as: UTF8.self))
            }
            try results.joined(separator: "\n").write(
                to: output.appendingPathComponent(file.lastPathComponent), atomically: true, encoding: .utf8)
            print("CB-EVAL \(file.lastPathComponent)", reasons.sorted { $0.value > $1.value }.map { "\($0.key)=\($0.value)" })
        }
    }
}
