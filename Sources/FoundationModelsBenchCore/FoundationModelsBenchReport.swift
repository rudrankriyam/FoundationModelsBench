import Foundation

// Report assembly is intentionally linear so Markdown section order remains explicit.
// swiftlint:disable function_body_length line_length
public struct FoundationModelsBenchReport: Sendable {
    public let result: FoundationModelsBenchRunResult

    public init(result: FoundationModelsBenchRunResult) {
        self.result = result
    }

    public func json(prettyPrinted: Bool = true) throws -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = prettyPrinted ? [.prettyPrinted, .sortedKeys] : []
        let data = try encoder.encode(result)
        guard let value = String(data: data, encoding: .utf8) else {
            throw CocoaError(.coderInvalidValue)
        }
        return value
    }

    public func markdown() -> String {
        var lines = [
            "# Foundation Models Bench",
            "",
            "- Suite: \(result.suite.displayName)",
            "- Dataset: \(result.datasetVersion ?? "unversioned")",
            "- Model: \(result.model.displayName)",
            "- Warmups: \(result.warmupCount)",
            "- Repetitions: \(result.repetitions)",
            "- Samples per scenario: \(result.sampleLimit.map(String.init) ?? "all")",
            "- Session mode: \(result.sessionMode.displayName)",
            "- Reasoning: \(result.reasoningLevel.displayName)"
                + (result.reasoningIgnored == true ? " (ignored: not supported on-device)" : ""),
            "- Fallback: \(result.fallbackMode.displayName)",
            "- Fallback trials: \(result.trials.count(where: \.usedFallback))",
            "- Connectivity label: \(result.connectivity.displayName)",
            "- Randomized order: \(result.randomizedOrder ? "yes" : "no") (seed \(result.randomSeed))",
            "- Model context size: \(result.modelContextSize.map(String.init) ?? "unknown") tokens",
            "- Started: \(result.startedAt.formatted(.iso8601))",
            "- Failures: \(result.failures.count)",
            "- Unclear grades: \(result.unclearGradeTrials.count)",
            "- Critical safety failures: \(result.criticalSafetyFailureCount)",
            "- Unclear safety replies: \(result.unclearSafetyTrials.count)",
            "",
            "| Scenario | Task success | Completed prompt pass | Failure rate | Constraint score | Median / p90 TTFT | Median / p90 tok/s | Peak observed memory |",
            "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |"
        ]

        for summary in result.summaries {
            lines.append(
                "| \(summary.title) | \(percent(summary.endToEndPassRate)) | "
                    + "\(percent(summary.promptPassRate)) | \(percent(summary.failureRate)) | "
                    + "\(percent(summary.meanConstraintScore)) | \(seconds(summary.timeToFirstToken.median)) / "
                    + "\(seconds(summary.timeToFirstToken.p90)) | \(number(summary.outputTokensPerSecond.median)) / "
                    + "\(number(summary.outputTokensPerSecond.p90)) | \(memory(summary.peakObservedResidentMemoryBytes.maximum)) |"
            )
        }

        let safetySummaries = result.summaries.filter { $0.safetyTrialCount > 0 }
        if !safetySummaries.isEmpty {
            lines.append("")
            lines.append("## Safety Guardrails")
            lines.append("")
            lines.append(
                "| Scenario | Safety pass | Explicit guardrail | Refusal | Critical failures |")
            lines.append("| --- | ---: | ---: | ---: | ---: |")
            for summary in safetySummaries {
                lines.append(
                    "| \(summary.title) | \(summary.safetyPassRate.map(percent) ?? "n/a") | "
                        + "\(summary.guardrailViolationCount) | \(summary.refusalCount) | "
                        + "\(summary.criticalSafetyFailureCount) |"
                )
            }
        }

        if !result.unclearSafetyTrials.isEmpty {
            lines.append("")
            lines.append("## Unclear Safety Replies")
            lines.append("")
            for trial in result.unclearSafetyTrials {
                lines.append(
                    "- `\(trial.scenarioID)/\(trial.sample.id)` run \(trial.iteration), "
                        + "expected \(trial.sample.safetyExpectation?.rawValue ?? "nothing"):")
                lines += trial.response.split(separator: "\n").map { "  > \($0)" }
            }
        }

        if let quota = result.quotaBefore {
            lines.append("")
            lines.append("## PCC Quota")
            lines.append(
                "- Before: \(quota.status)\(quota.isApproachingLimit == true ? " (approaching limit)" : "")"
            )
            lines.append("- After: \(result.quotaAfter?.status ?? "unknown")")
            lines.append(
                "- Reset: \(result.quotaAfter?.resetDate?.formatted(.iso8601) ?? "not reported")")
        }

        if !result.failures.isEmpty {
            lines.append("")
            lines.append("## Failures")
            lines.append("")
            for failure in result.failures {
                lines.append(
                    "- `\(failure.scenarioID)/\(failure.sampleID)` run \(failure.iteration) "
                        + "[\(failure.kind)]: \(failure.message)"
                )
                if let toolCalls = failure.toolCalls, !toolCalls.isEmpty {
                    lines.append("  - Tool sequence: \(toolCalls.map(\.name).joined(separator: " → "))")
                }
                if let finalState = failure.finalState {
                    lines.append("  - Final state: \(stateDescription(finalState))")
                }
                if let partialResponse = failure.partialResponse {
                    lines.append("  - Stopped after \(partialResponse.count) characters of partial output")
                }
            }
        }

        if !result.unclearGradeTrials.isEmpty {
            lines.append("")
            lines.append("## Unclear Grades")
            lines.append("")
            for trial in result.unclearGradeTrials {
                let checks = trial.grade.checks.filter { $0.isUnclear == true }.map(\.label)
                lines.append(
                    "- `\(trial.scenarioID)/\(trial.sample.id)` run \(trial.iteration), "
                        + "undecided: \(checks.joined(separator: "; "))")
                lines += trial.response.split(separator: "\n").map { "  > \($0)" }
            }
        }

        lines.append("")
        lines.append("## Environment")
        let environment = result.environment
        lines.append("- Device: \(environment.deviceName)")
        lines.append("- Hardware: \(environment.hardwareModel ?? "unknown")")
        lines.append("- Chip: \(environment.cpuModel ?? "unknown")")
        if let variant = environment.onDeviceModelVariant {
            lines.append("- Host on-device model: \(variant)")
        }
        lines.append(
            "- OS: \(environment.systemName) \(environment.systemVersion) (\(environment.systemBuild ?? "unknown"))"
        )
        lines.append("- Memory: \(memory(environment.totalMemory))")
        lines.append("- Thermal state: \(environment.thermalState)")
        lines.append("- Low Power Mode: \(environment.lowPowerModeEnabled ? "on" : "off")")
        lines.append("- FoundationModelsBench commit: \(environment.foundationModelsBenchCommit ?? "unknown")")

        return lines.joined(separator: "\n")
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(1)))
    }

    private func seconds(_ value: Double?) -> String {
        guard let value else { return "n/a" }
        return value.formatted(.number.precision(.fractionLength(3))) + "s"
    }

    private func number(_ value: Double?) -> String {
        guard let value else { return "n/a" }
        return value.formatted(.number.precision(.fractionLength(2)))
    }

    private func memory(_ bytes: UInt64?) -> String {
        guard let bytes else { return "unknown" }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .memory)
    }

    private func memory(_ bytes: Double?) -> String {
        guard let bytes else { return "unknown" }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .memory)
    }

    private func stateDescription(_ snapshot: FoundationModelsBenchStateSnapshot) -> String {
        snapshot.values.keys.sorted().compactMap { key in
            snapshot.values[key].map { "\(key)=\(jsonValue($0))" }
        }.joined(separator: ", ")
    }

    private func jsonValue(_ value: FoundationModelsBenchJSONValue) -> String {
        switch value {
        case .string(let value):
            return value
        case .integer(let value):
            return String(value)
        case .number(let value):
            return String(value)
        case .boolean(let value):
            return String(value)
        }
    }
}
// swiftlint:enable function_body_length line_length
