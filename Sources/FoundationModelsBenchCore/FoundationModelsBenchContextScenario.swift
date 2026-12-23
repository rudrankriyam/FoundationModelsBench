import Foundation

extension FoundationModelsBenchScenarioCatalog {
    /// Hides one key in filler that takes up about 50% or 85% of the model's context window.
    ///
    /// A record is 20 tokens for the on-device model on OS 27. The size depends only on
    /// `contextSize`, so a replay can rebuild the same prompts from a report.
    public static func contextLimitScenario(
        contextSize: Int
    ) -> FoundationModelsBenchScenario {
        let samples = [50, 85].flatMap { fill in
            [10, 50, 90].map { depth in
                let count = max(1, contextSize * fill / 100 / 20)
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
