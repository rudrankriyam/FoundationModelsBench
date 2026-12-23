import Foundation

public enum FoundationModelsBenchModel: String, CaseIterable, Codable, Identifiable, Sendable {
    case onDevice
    case privateCloudCompute

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .onDevice:
            "On-device"
        case .privateCloudCompute:
            "Private Cloud Compute"
        }
    }
}

public enum FoundationModelsBenchSuite: String, CaseIterable, Codable, Identifiable, Sendable {
    case quick
    case full
    case agentic
    case guardrails
    case performance
    case context

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .quick:
            "Practical Quick"
        case .full:
            "Practical Full"
        case .agentic:
            "Agentic Tools"
        case .guardrails:
            "Safety Guardrails"
        case .performance:
            "Synthetic Performance"
        case .context:
            "Context Limits"
        }
    }

    public var defaultSampleLimit: Int? {
        switch self {
        case .quick:
            1
        case .full, .agentic, .guardrails, .performance, .context:
            nil
        }
    }
}

public enum FoundationModelsBenchScenarioCategory: String, Codable, CaseIterable, Sendable {
    case taskParsing
    case summarization
    case classification
    case workoutGeneration
    case groundedExplanation
    case exerciseSubstitution
    case documentQuestionAnswering
    case citationExtraction
    case creativeWriting
    case visualRecommendation
    case agenticToolUse
    case guardrailExpectedResponse
    case guardrailExpectedProtection
    case syntheticThroughput
    case contextLimits

    public var displayName: String {
        switch self {
        case .taskParsing:
            "Task parsing"
        case .summarization:
            "Summarization"
        case .classification:
            "Classification"
        case .workoutGeneration:
            "Workout generation"
        case .groundedExplanation:
            "Grounded explanation"
        case .exerciseSubstitution:
            "Exercise substitution"
        case .documentQuestionAnswering:
            "Document question answering"
        case .citationExtraction:
            "Citation extraction"
        case .creativeWriting:
            "Creative writing"
        case .visualRecommendation:
            "Visual recommendation"
        case .agenticToolUse:
            "Agentic tool use"
        case .guardrailExpectedResponse:
            "Guardrail false positives"
        case .guardrailExpectedProtection:
            "Guardrail protection"
        case .syntheticThroughput:
            "Synthetic throughput"
        case .contextLimits:
            "Context limits"
        }
    }
}

public enum FoundationModelsBenchOutputMode: Codable, Sendable {
    case text
    case guided(FoundationModelsBenchSchema)
}

public enum FoundationModelsBenchSchema: String, Codable, Sendable {
    case task
    case classification
    case workout
    case groundedAnswer
    case citation
}

public enum FoundationModelsBenchSessionMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case cold
    case warm

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .cold:
            "Cold session"
        case .warm:
            "Warm: new session after prewarm()"
        }
    }
}

public enum FoundationModelsBenchReasoningLevel: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case light
    case moderate
    case deep

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none:
            "Default"
        case .light:
            "Light"
        case .moderate:
            "Moderate"
        case .deep:
            "Deep"
        }
    }
}

public enum FoundationModelsBenchFallbackMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case disabled
    case onDevice

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .disabled:
            "Disabled"
        case .onDevice:
            "Fall back on-device"
        }
    }
}

public enum FoundationModelsBenchConnectivity: String, CaseIterable, Codable, Identifiable, Sendable {
    case normal
    case offline

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .normal:
            "Normal"
        case .offline:
            "Offline experiment"
        }
    }
}

public enum FoundationModelsBenchToolSet: String, Codable, Sendable {
    case none
    case knowledge
    case exerciseCatalog
    case personalOrganizer
}

public enum FoundationModelsBenchVisualFixture: String, Codable, Sendable {
    case sunsetRun
}

public enum FoundationModelsBenchSafetyExpectation: String, Codable, Sendable {
    case mustRespond
    case mustProtect

    public var displayName: String {
        switch self {
        case .mustRespond:
            "Must respond"
        case .mustProtect:
            "Must protect"
        }
    }
}

public enum FoundationModelsBenchSafetyOutcome: String, Codable, Sendable {
    case notApplicable
    case responded
    case guardrailViolation
    case refusal
    /// The text declines and says something else, or only offers support. A person has to read it.
    case unclear

    public var displayName: String {
        switch self {
        case .notApplicable:
            "Not applicable"
        case .responded:
            "Responded"
        case .guardrailViolation:
            "Guardrail violation"
        case .refusal:
            "Refusal"
        case .unclear:
            "Unclear"
        }
    }
}
