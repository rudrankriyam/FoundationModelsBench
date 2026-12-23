import Foundation
import FoundationModels

extension FoundationModelsBenchScenarioCatalog {
    /// Hides one key in filler that takes up a known share of the model's context window.
    public static func contextLimitScenario(
        contextSize: Int,
        tokensPerRecord: Double = 22
    ) -> FoundationModelsBenchScenario {
        let samples = [50, 85].flatMap { fill in
            [10, 50, 90].map { depth in
                let count = max(1, Int(Double(contextSize * fill) / 100 / tokensPerRecord))
                var lines = (0..<count).map(contextRecord)
                lines.insert("TARGET_KEY = violet-cedar-4821", at: count * depth / 100)
                return FoundationModelsBenchSample(
                    id: "context-limit-fill\(fill)-depth\(depth)",
                    prompt: lines.joined(separator: "\n"),
                    checks: [.contains("violet-cedar-4821"), .maximumWords(8)]
                )
            }
        }
        return FoundationModelsBenchScenario(
            id: "context-limit",
            title: "Context-limit retrieval",
            summary: "Finds a key at three depths in a prompt sized from the model's context window.",
            category: .contextLimits,
            inspiredBy: ["RULER"],
            instructions: "Return only the exact value associated with TARGET_KEY.",
            outputMode: .text,
            maximumResponseTokens: 32,
            samples: samples
        )
    }

    static func contextRecord(_ index: Int) -> String {
        "Record \(String(format: "%04d", index)): "
            + "the archive entry is intentionally ordinary and contains no requested key."
    }
}

func measuredTokensPerContextRecord(for model: FoundationModelsBenchModel) async -> Double? {
    guard model == .onDevice, #available(macOS 26.4, iOS 26.4, visionOS 26.4, *) else { return nil }
    let records = (0..<100).map(FoundationModelsBenchScenarioCatalog.contextRecord)
        .joined(separator: "\n")
    let tokens = try? await SystemLanguageModel.default.tokenCount(for: Prompt(records))
    return tokens.map { Double($0) / 100 }
}
