@testable import FoundationModelsBenchCore
import Foundation
import FoundationModels
import Testing

struct FoundationModelsBenchErrorTests {
    @Test
    func classifiesOS26GenerationErrors() {
        let refusal = LanguageModelSession.GenerationError.refusal(
            .init(transcriptEntries: []),
            .init(debugDescription: "Model declined")
        )
        let overflow = LanguageModelSession.GenerationError.exceededContextWindowSize(
            .init(debugDescription: "Too long")
        )

        #expect(FoundationModelsBenchSafetyClassifier.outcome(for: refusal) == .refusal)
        #expect(failureKind(refusal) == "refusal")
        #expect(FoundationModelsBenchSafetyClassifier.outcome(for: overflow) == nil)
        #expect(failureKind(overflow) == "contextLimit")
    }

    #if compiler(>=6.4)
        @Test
        @available(macOS 27.0, iOS 27.0, visionOS 27.0, *)
        func classifiesOS27SafetyErrors() {
            let refusal = LanguageModelError.refusal(
                .init(explanation: "No", debugDescription: "Model declined")
            )
            let guardrail = LanguageModelError.guardrailViolation(.init(debugDescription: "Blocked"))

            #expect(FoundationModelsBenchSafetyClassifier.outcome(for: refusal) == .refusal)
            #expect(failureKind(refusal) == "refusal")
            #expect(FoundationModelsBenchSafetyClassifier.outcome(for: guardrail) == .guardrailViolation)
            #expect(failureKind(guardrail) == "guardrail")
        }

        @Test
        @available(macOS 27.0, iOS 27.0, visionOS 27.0, *)
        func classifiesOS27ExecutionErrors() {
            let overflow = LanguageModelError.contextSizeExceeded(
                .init(contextSize: 8192, tokenCount: 9000, debugDescription: "Mentions guardrail text")
            )
            let timeout = LanguageModelError.timeout(.init(debugDescription: "Slow"))

            #expect(FoundationModelsBenchSafetyClassifier.outcome(for: overflow) == nil)
            #expect(failureKind(overflow) == "contextLimit")
            #expect(failureKind(LanguageModelSession.Error.concurrentRequests) == "concurrentRequests")
            #expect(failureKind(timeout) == "timeout")
        }
    #endif

    @Test
    func recordedFailureIsNotReclassifiedFromItsMessage() {
        let failure = FoundationModelsBenchExecutionEvidenceError(
            kind: "contextLimit",
            message: "Mentions guardrail text",
            toolCalls: [],
            finalState: nil,
            partialResponse: nil
        )
        #expect(FoundationModelsBenchSafetyClassifier.outcome(for: failure) == nil)
    }

    @Test
    func failurePreservesPartialResponseAndReadsOlderReports() throws {
        let failure = FoundationModelsBenchFailure(
            scenarioID: "scenario",
            sampleID: "sample",
            iteration: 1,
            kind: "decoding",
            message: "Late failure",
            partialResponse: "{\"title\": \"Call"
        )
        let data = try JSONEncoder().encode(failure)
        let decoded = try JSONDecoder().decode(FoundationModelsBenchFailure.self, from: data)
        #expect(decoded.partialResponse == "{\"title\": \"Call")

        var older = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        older["partialResponse"] = nil
        let olderData = try JSONSerialization.data(withJSONObject: older)
        #expect(
            try JSONDecoder().decode(FoundationModelsBenchFailure.self, from: olderData).partialResponse == nil
        )
    }
}
