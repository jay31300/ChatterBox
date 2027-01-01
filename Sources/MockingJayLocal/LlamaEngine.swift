import MockingJayCore
import Foundation
import llama

/// How a model expects its conversation to be written. Kept with the model file, because using
/// the wrong markers quietly ruins the output.
public struct PromptFormat: Sendable {
    public var render: @Sendable (CleanupRequest) -> String
    public var stops: [String]
    public init(stops: [String] = [], render: @escaping @Sendable (CleanupRequest) -> String) {
        self.render = render
        self.stops = stops
    }
}

/// One loaded GGUF model. All llama.cpp calls run on `queue`, which is what makes this safe to share.
final class LlamaEngine: @unchecked Sendable {
    struct Output: Sendable {
        var text: String
        var finishedNaturally: Bool
        var generated: Int
        var reusedPrompt: Int
        var acceptedDrafts: Int
    }

    private let queue = DispatchQueue(label: "mockingjay.llama", qos: .userInteractive)
    private let model: OpaquePointer
    private let context: OpaquePointer
    private let vocab: OpaquePointer
    private let contextSize: Int
    private var cached: [llama_token] = []
    private static let batchSize = 512
    private static let start: Void = {
        llama_backend_init()
        // llama.cpp logs prompts at some levels, so silence it completely.
        llama_log_set({ _, _, _ in }, nil)
    }()

    init(path: String, contextSize: Int = 4_096, useGPU: Bool = true) throws {
        _ = Self.start
        var modelSettings = llama_model_default_params()
        modelSettings.n_gpu_layers = useGPU ? -1 : 0
        // An empty device list is the only way to keep llama.cpp off the graphics chip entirely.
        var noDevices: [ggml_backend_dev_t?] = [nil]
        let loaded = noDevices.withUnsafeMutableBufferPointer { list in
            if !useGPU { modelSettings.devices = list.baseAddress }
            return llama_model_load_from_file(path, modelSettings)
        }
        guard let model = loaded else {
            throw ProviderError.notReady("Clean-up model could not be loaded")
        }
        var settings = llama_context_default_params()
        settings.n_ctx = UInt32(contextSize)
        settings.n_batch = UInt32(Self.batchSize)
        settings.n_ubatch = UInt32(Self.batchSize)
        let threads = Int32(min(4, ProcessInfo.processInfo.activeProcessorCount))
        settings.n_threads = threads
        settings.n_threads_batch = threads
        settings.offload_kqv = useGPU
        settings.op_offload = useGPU
        // Needed to rewind after a wrong guess on models with sliding-window attention.
        settings.swa_full = true
        guard let context = llama_init_from_model(model, settings), let vocab = llama_model_get_vocab(model) else {
            llama_model_free(model)
            throw ProviderError.notReady("Clean-up model could not be started")
        }
        self.model = model
        self.context = context
        self.vocab = vocab
        self.contextSize = contextSize
    }

    deinit {
        llama_free(context)
        llama_model_free(model)
    }

    func generate(_ prompt: String, stops: [String], maxTokens: Int, deadline: ContinuousClock.Instant,
                  draftTokens: Int = 6, isCancelled: @escaping @Sendable () -> Bool) async throws -> Output {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result {
                    try self.run(prompt, stops: stops, maxTokens: maxTokens, deadline: deadline,
                                 draftTokens: draftTokens, isCancelled: isCancelled)
                })
            }
        }
    }

    private func run(_ prompt: String, stops: [String], maxTokens: Int, deadline: ContinuousClock.Instant,
                     draftTokens: Int, isCancelled: () -> Bool) throws -> Output {
        func check() throws {
            if isCancelled() { throw ProviderError.cancelled }
            if ContinuousClock.now >= deadline { throw ProviderError.timedOut }
        }
        let tokens = try tokenize(prompt)
        guard !tokens.isEmpty, tokens.count + maxTokens < contextSize else {
            throw ProviderError.badResponse("Dictation too long for the local model")
        }
        let memory = llama_get_memory(context)

        // The fixed instructions are the same every time, so keep them and only read what changed.
        var shared = zip(cached, tokens).prefix { $0 == $1 }.count
        shared = min(shared, tokens.count - 1)
        if shared == 0 || !llama_memory_seq_rm(memory, 0, Int32(shared), -1) {
            llama_memory_clear(memory, false)
            shared = 0
        }
        cached = Array(tokens[..<shared])

        var next: llama_token = 0
        var position = shared
        while position < tokens.count {
            try check()
            let end = min(position + Self.batchSize, tokens.count)
            next = try decode(Array(tokens[position..<end]), at: position, keepAll: false)[0]
            position = end
        }

        // Clean text mostly repeats the transcript, so guess the next words from it and let the
        // model check several at once. The result is identical to generating one token at a time.
        var history = tokens
        var output: [llama_token] = []
        var accepted = 0
        var bytes: [UInt8] = []
        while output.count < maxTokens {
            try check()
            if llama_vocab_is_eog(vocab, next) {
                return Output(text: String(decoding: bytes, as: UTF8.self), finishedNaturally: true,
                              generated: output.count, reusedPrompt: shared, acceptedDrafts: accepted)
            }
            output.append(next)
            history.append(next)
            bytes += piece(next)
            if let trimmed = Self.cut(bytes, at: stops) {
                return Output(text: trimmed, finishedNaturally: true, generated: output.count,
                              reusedPrompt: shared, acceptedDrafts: accepted)
            }
            let draft = Self.guess(history, count: min(draftTokens, maxTokens - output.count))
            let answers = try decode([next] + draft, at: position, keepAll: true)
            position += 1
            next = answers[0]
            var matched = 0
            while matched < draft.count, draft[matched] == next, !llama_vocab_is_eog(vocab, next) {
                output.append(next)
                history.append(next)
                bytes += piece(next)
                matched += 1
                next = answers[matched]
            }
            accepted += matched
            position += matched
            if matched < draft.count, !llama_memory_seq_rm(memory, 0, Int32(position), -1) {
                // This model cannot rewind. Start afresh next time rather than continue with bad state.
                llama_memory_clear(memory, false)
                cached = []
                throw ProviderError.badResponse("Model does not support rewinding")
            }
            if let trimmed = Self.cut(bytes, at: stops) {
                return Output(text: trimmed, finishedNaturally: true, generated: output.count,
                              reusedPrompt: shared, acceptedDrafts: accepted)
            }
        }
        return Output(text: String(decoding: bytes, as: UTF8.self), finishedNaturally: false,
                      generated: output.count, reusedPrompt: shared, acceptedDrafts: accepted)
    }

    /// Runs the tokens and returns the most likely next token after each (or only after the last).
    private func decode(_ tokens: [llama_token], at position: Int, keepAll: Bool) throws -> [llama_token] {
        var batch = llama_batch_init(Int32(tokens.count), 0, 1)
        defer { llama_batch_free(batch) }
        batch.n_tokens = Int32(tokens.count)
        for (index, token) in tokens.enumerated() {
            batch.token[index] = token
            batch.pos[index] = Int32(position + index)
            batch.n_seq_id[index] = 1
            batch.seq_id[index]?[0] = 0
            batch.logits[index] = keepAll || index == tokens.count - 1 ? 1 : 0
        }
        guard llama_decode(context, batch) == 0 else {
            llama_memory_clear(llama_get_memory(context), false)
            cached = []
            throw ProviderError.badResponse("Local model failed while running")
        }
        // Only the prompt is worth keeping between dictations.
        if !keepAll { cached += tokens }
        let size = Int(llama_vocab_n_tokens(vocab))
        let wanted = keepAll ? Array(tokens.indices) : [tokens.count - 1]
        return try wanted.map { index in
            guard let scores = llama_get_logits_ith(context, Int32(index)) else {
                throw ProviderError.badResponse("Local model returned nothing")
            }
            var best = 0
            for candidate in 1..<size where scores[candidate] > scores[best] { best = candidate }
            return llama_token(best)
        }
    }

    private func tokenize(_ text: String) throws -> [llama_token] {
        let bytes = Array(text.utf8CString)
        let length = Int32(bytes.count - 1)
        var tokens = [llama_token](repeating: 0, count: Int(length) + 8)
        let count = llama_tokenize(vocab, bytes, length, &tokens, Int32(tokens.count), true, true)
        guard count >= 0 else { throw ProviderError.badResponse("Dictation could not be prepared") }
        return Array(tokens.prefix(Int(count)))
    }

    private func piece(_ token: llama_token) -> [UInt8] {
        var buffer = [CChar](repeating: 0, count: 256)
        let count = llama_token_to_piece(vocab, token, &buffer, 256, 0, false)
        return count > 0 ? buffer.prefix(Int(count)).map { UInt8(bitPattern: $0) } : []
    }

    /// Finds the latest earlier place that ends the same way and returns what came next there.
    static func guess(_ history: [llama_token], count: Int) -> [llama_token] {
        guard count > 0 else { return [] }
        for length in stride(from: 3, through: 1, by: -1) where history.count > length {
            let tail = Array(history.suffix(length))
            var start = history.count - length - 1
            while start >= 0 {
                if history[start] == tail[0], Array(history[start..<(start + length)]) == tail {
                    let from = start + length
                    return Array(history[from..<min(from + count, history.count)])
                }
                start -= 1
            }
        }
        return []
    }

    private static func cut(_ bytes: [UInt8], at stops: [String]) -> String? {
        guard !stops.isEmpty else { return nil }
        let text = String(decoding: bytes, as: UTF8.self)
        let hit = stops.compactMap { text.range(of: $0)?.lowerBound }.min()
        return hit.map { String(text[..<$0]) }
    }
}
