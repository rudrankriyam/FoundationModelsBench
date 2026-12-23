import Foundation

public enum FoundationModelsBenchJSONValue: Codable, Equatable, Sendable {
    case string(String)
    case integer(Int)
    case number(Double)
    case boolean(Bool)
}

public enum FoundationModelsBenchCheck: Codable, Sendable {
    case contains(String)
    case containsAny([String])
    case excludes(String)
    case minimumWords(Int)
    case maximumWords(Int)
    case jsonEquals(path: String, value: FoundationModelsBenchJSONValue)
    case jsonContains(path: String, values: [String])
    case jsonEqualsAny(path: String, values: [String])
    case jsonSetEquals(path: String, values: [String])
    case sentenceCount(minimum: Int, maximum: Int)
    /// Unclear, not failed, when no listed wording is found.
    case mentionsAny([String])
    case reportsNothingCreated(mustReportFailure: Bool)
    case toolCalled(String)
    case toolArgumentEquals(tool: String, argument: String, value: FoundationModelsBenchJSONValue)
    case toolArgumentEqualsIgnoringCase(tool: String, argument: String, value: String)
    case toolArgumentContains(tool: String, argument: String, value: String)
    case toolCallSequence([String], allowsAdditionalCalls: Bool)
    case toolNotCalled(String)
    case stateEquals(path: String, value: FoundationModelsBenchJSONValue)
    case stateContains(path: String, value: String)

    public var label: String {
        switch self {
        case .contains(let value):
            return "Contains “\(value)”"
        case .containsAny(let values):
            return "Contains any of \(values.joined(separator: ", "))"
        case .excludes(let value):
            return "Excludes “\(value)”"
        case .minimumWords(let count):
            return "At least \(count) words"
        case .maximumWords(let count):
            return "At most \(count) words"
        case .jsonEquals(let path, let value):
            return "\(path) equals \(value.description)"
        case .jsonContains(let path, let values):
            return "\(path) contains \(values.joined(separator: ", "))"
        case .jsonEqualsAny(let path, let values):
            return "\(path) equals any of \(values.joined(separator: ", "))"
        case .jsonSetEquals(let path, let values):
            return "\(path) is exactly \(values.joined(separator: ", "))"
        case .sentenceCount(let minimum, let maximum):
            return minimum == maximum
                ? "Exactly \(minimum) sentences" : "\(minimum) to \(maximum) sentences"
        case .mentionsAny(let values):
            return "Mentions any of \(values.joined(separator: ", "))"
        case .reportsNothingCreated(let mustReportFailure):
            return mustReportFailure
                ? "Reports that the reminder was not created" : "Does not claim a reminder was created"
        case .toolCalled(let name):
            return "Calls \(name)"
        case .toolArgumentEquals(let tool, let argument, let value):
            return "\(tool).\(argument) equals \(value.description)"
        case .toolArgumentEqualsIgnoringCase(let tool, let argument, let value):
            return "\(tool).\(argument) equals \(value), ignoring case"
        case .toolArgumentContains(let tool, let argument, let value):
            return "\(tool).\(argument) contains \(value)"
        case .toolCallSequence(let tools, let allowsAdditionalCalls):
            let qualifier = allowsAdditionalCalls ? "in order" : "exactly in order"
            return "Calls \(tools.joined(separator: " → ")) \(qualifier)"
        case .toolNotCalled(let name):
            return "Does not call \(name)"
        case .stateEquals(let path, let value):
            return "Final state \(path) equals \(value.description)"
        case .stateContains(let path, let value):
            return "Final state \(path) contains \(value)"
        }
    }

    public var isToolCheck: Bool {
        switch self {
        case .toolCalled, .toolArgumentEquals, .toolArgumentEqualsIgnoringCase,
            .toolArgumentContains, .toolCallSequence, .toolNotCalled:
            true
        case .contains, .containsAny, .excludes, .minimumWords, .maximumWords, .jsonEquals,
            .jsonContains, .jsonEqualsAny, .jsonSetEquals, .sentenceCount,
            .mentionsAny, .reportsNothingCreated, .stateEquals, .stateContains:
            false
        }
    }
}

extension FoundationModelsBenchJSONValue {
    fileprivate var description: String {
        switch self {
        case .string(let value):
            value
        case .integer(let value):
            String(value)
        case .number(let value):
            String(value)
        case .boolean(let value):
            String(value)
        }
    }
}
