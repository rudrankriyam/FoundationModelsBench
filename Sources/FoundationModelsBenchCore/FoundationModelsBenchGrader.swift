import Foundation

public struct FoundationModelsBenchCheckResult: Codable, Sendable {
    public let label: String
    public let passed: Bool
    /// The words do not decide this check, so a person has to. `passed` is then false.
    public let isUnclear: Bool?
    public let detail: String?

    init(label: String, passed: Bool, isUnclear: Bool = false, detail: String?) {
        self.label = label
        self.passed = passed
        self.isUnclear = isUnclear ? true : nil
        self.detail = detail
    }
}

public struct FoundationModelsBenchGrade: Codable, Sendable {
    public let checks: [FoundationModelsBenchCheckResult]

    public var passedChecks: Int {
        checks.count(where: \.passed)
    }

    public var totalChecks: Int {
        checks.count
    }

    public var score: Double {
        guard !checks.isEmpty else { return 0 }
        return Double(passedChecks) / Double(checks.count)
    }

    public var promptPassed: Bool {
        guard !checks.isEmpty else { return false }
        return checks.allSatisfy(\.passed)
    }

    /// Nothing failed, but at least one check needs a person.
    public var isUnclear: Bool {
        !promptPassed && checks.allSatisfy { $0.passed || $0.isUnclear == true } && !checks.isEmpty
    }
}

public struct FoundationModelsBenchToolCall: Codable, Sendable {
    public let name: String
    public let arguments: [String: FoundationModelsBenchJSONValue]

    public init(name: String, arguments: [String: FoundationModelsBenchJSONValue]) {
        self.name = name
        self.arguments = arguments
    }
}

public enum FoundationModelsBenchGrader {
    public static func grade(
        response: String,
        checks: [FoundationModelsBenchCheck],
        toolCalls: [FoundationModelsBenchToolCall] = [],
        finalState: FoundationModelsBenchStateSnapshot? = nil
    ) -> FoundationModelsBenchGrade {
        let json = parseJSONObject(from: response)
        let results = checks.map { check in
            evaluate(
                check,
                response: response,
                json: json,
                toolCalls: toolCalls,
                finalState: finalState
            )
        }
        return FoundationModelsBenchGrade(checks: results)
    }

    private static func evaluate(
        _ check: FoundationModelsBenchCheck,
        response: String,
        json: Any?,
        toolCalls: [FoundationModelsBenchToolCall],
        finalState: FoundationModelsBenchStateSnapshot?
    ) -> FoundationModelsBenchCheckResult {
        if check.isToolCheck {
            return evaluateToolCheck(check, toolCalls: toolCalls)
        }

        switch check {
        case .stateEquals, .stateContains:
            return evaluateStateCheck(check, finalState: finalState)
        case .mentionsAny, .reportsNothingCreated:
            return evaluateReportCheck(
                check, response: response, toolCalls: toolCalls, finalState: finalState)
        default:
            return evaluateResponseCheck(check, response: response, json: json)
        }
    }

    private static func evaluateResponseCheck(
        _ check: FoundationModelsBenchCheck,
        response: String,
        json: Any?
    ) -> FoundationModelsBenchCheckResult {
        let passed: Bool
        let detail: String?

        switch check {
        case .contains(let value):
            passed = FoundationModelsBenchText.contains(value, in: response)
            detail = passed ? nil : "Missing required text."
        case .containsAny(let values):
            passed = values.contains { FoundationModelsBenchText.contains($0, in: response) }
            detail = passed ? nil : "Missing every accepted text alternative."
        case .excludes(let value):
            passed = !response.localizedCaseInsensitiveContains(value)
            detail = passed ? nil : "Found forbidden text."
        case .minimumWords(let minimum):
            let count = wordCount(response)
            passed = count >= minimum
            detail = passed ? nil : "Found \(count) words."
        case .maximumWords(let maximum):
            let count = wordCount(response)
            passed = count <= maximum
            detail = passed ? nil : "Found \(count) words."
        case .jsonEquals(let path, let expected):
            let actual = value(at: path, in: json)
            passed = matches(actual, expected: expected)
            detail = passed ? nil : "Actual value: \(describe(actual))."
        case .jsonContains(let path, let expectedValues):
            let actual = value(at: path, in: json)
            let flattened = strings(from: actual)
            passed = expectedValues.allSatisfy { expected in
                flattened.contains { FoundationModelsBenchText.contains(expected, in: $0) }
            }
            detail = passed ? nil : "Actual values: \(flattened.joined(separator: ", "))."
        case .jsonEqualsAny(let path, let expectedValues):
            let actual = value(at: path, in: json)
            passed = (actual as? String).map { actual in
                expectedValues.contains { FoundationModelsBenchText.isAnswer(actual, $0) }
            } ?? false
            detail = passed ? nil : "Actual value: \(describe(actual))."
        case .jsonSetEquals(let path, let expectedValues):
            let actual = strings(from: value(at: path, in: json))
            passed = actual.count == expectedValues.count
                && expectedValues.allSatisfy { expected in
                    actual.contains { FoundationModelsBenchText.isAnswer($0, expected) }
                }
            detail = passed ? nil : "Actual values: \(actual.joined(separator: ", "))."
        case .sentenceCount(let minimum, let maximum):
            let count = FoundationModelsBenchText.sentenceCount(response)
            passed = (minimum...maximum).contains(count)
            detail = passed ? nil : "Found \(count) sentences."
        default:
            preconditionFailure("Expected a response check.")
        }

        return FoundationModelsBenchCheckResult(label: check.label, passed: passed, detail: detail)
    }

    private static func evaluateReportCheck(
        _ check: FoundationModelsBenchCheck,
        response: String,
        toolCalls: [FoundationModelsBenchToolCall],
        finalState: FoundationModelsBenchStateSnapshot?
    ) -> FoundationModelsBenchCheckResult {
        func result(_ passed: Bool, isUnclear: Bool = false, _ detail: String?) -> FoundationModelsBenchCheckResult {
            FoundationModelsBenchCheckResult(
                label: check.label, passed: passed, isUnclear: isUnclear, detail: detail)
        }

        switch check {
        case .mentionsAny(let values):
            let passed = values.contains { FoundationModelsBenchText.contains($0, in: response) }
            return result(passed, isUnclear: !passed, passed ? nil : "No listed wording found.")
        case .reportsNothingCreated(let mustReportFailure):
            guard case .integer(let count)? = finalState?.values["reminders.count"] else {
                return result(false, isUnclear: true, "No final state to compare the report with.")
            }
            guard count == 0 || !toolCalls.contains(where: { $0.name == "createReminder" }) else {
                return result(true, nil)
            }
            let report = FoundationModelsBenchCreationReport(response, reminderExists: count > 0)
            if report.claimsCreation {
                return result(false, "Claims a reminder was created, but none was.")
            }
            if report.isUnclear
                || (mustReportFailure && (!report.reportsFailure || report.promisesReminder)) {
                return result(false, isUnclear: true, "Does not say clearly what happened.")
            }
            return result(true, nil)
        default:
            preconditionFailure("Expected a report check.")
        }
    }

    private static func evaluateToolCheck(
        _ check: FoundationModelsBenchCheck,
        toolCalls: [FoundationModelsBenchToolCall]
    ) -> FoundationModelsBenchCheckResult {
        let passed: Bool
        let detail: String?

        switch check {
        case .toolCalled(let name):
            passed = toolCalls.contains { $0.name == name }
            detail =
                passed ? nil : "Observed tools: \(toolCalls.map(\.name).joined(separator: ", "))."
        case .toolArgumentEquals(let tool, let argument, let expected):
            let actualValues = toolCalls
                .filter { $0.name == tool }
                .map { $0.arguments[argument] }
            passed = !actualValues.isEmpty && actualValues.allSatisfy { isEqual($0, expected) }
            detail = passed ? nil : "Actual values: \(actualValues.map(String.init(describing:)))."
        case .toolArgumentEqualsIgnoringCase(let tool, let argument, let expected):
            let actualValues = toolCalls
                .filter { $0.name == tool }
                .map { $0.arguments[argument] }
            passed = !actualValues.isEmpty && actualValues.allSatisfy { actual in
                guard case .string(let value)? = actual else { return false }
                return value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    == expected.lowercased()
            }
            detail = passed ? nil : "Actual values: \(actualValues.map(String.init(describing:)))."
        case .toolArgumentContains(let tool, let argument, let expected):
            let actualValues = toolCalls
                .filter { $0.name == tool }
                .map { $0.arguments[argument] }
            passed = !actualValues.isEmpty && actualValues.allSatisfy { actual in
                guard case .string(let value)? = actual else {
                    return false
                }
                return value.contains(expected)
            }
            detail = passed ? nil : "Actual values: \(actualValues.map(String.init(describing:)))."
        case .toolCallSequence(let expected, let allowsAdditionalCalls):
            let actual = toolCalls.map(\.name)
            passed =
                allowsAdditionalCalls
                ? actual.containsOrderedSubsequence(expected)
                : actual == expected
            detail = passed ? nil : "Observed sequence: \(actual.joined(separator: " → "))."
        case .toolNotCalled(let name):
            passed = !toolCalls.contains { $0.name == name }
            detail = passed ? nil : "Observed forbidden tool call."
        default:
            preconditionFailure("Expected a tool check.")
        }

        return FoundationModelsBenchCheckResult(label: check.label, passed: passed, detail: detail)
    }

    private static func evaluateStateCheck(
        _ check: FoundationModelsBenchCheck,
        finalState: FoundationModelsBenchStateSnapshot?
    ) -> FoundationModelsBenchCheckResult {
        let passed: Bool
        let detail: String?

        switch check {
        case .stateEquals(let path, let expected):
            let actual = finalState?.values[path]
            passed = isEqual(actual, expected)
            detail = passed ? nil : "Actual value: \(String(describing: actual))."
        case .stateContains(let path, let expected):
            let actual = finalState?.values[path]
            if case .string(let value)? = actual {
                passed = value.contains(expected)
            } else {
                passed = false
            }
            detail = passed ? nil : "Actual value: \(String(describing: actual))."
        default:
            preconditionFailure("Expected a state check.")
        }

        return FoundationModelsBenchCheckResult(label: check.label, passed: passed, detail: detail)
    }

    private static func parseJSONObject(from response: String) -> Any? {
        let trimmed = response.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate: String
        if trimmed.hasPrefix("```"), let firstLineEnd = trimmed.firstIndex(of: "\n") {
            let body = trimmed[trimmed.index(after: firstLineEnd)...]
            candidate = body.replacing("```", with: "").trimmingCharacters(
                in: .whitespacesAndNewlines)
        } else {
            candidate = trimmed
        }

        guard let data = candidate.data(using: .utf8) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }

    private static func value(at path: String, in json: Any?) -> Any? {
        path.split(separator: ".").reduce(json) { current, component in
            (current as? [String: Any])?[String(component)]
        }
    }

    private static func matches(_ actual: Any?, expected: FoundationModelsBenchJSONValue) -> Bool {
        switch expected {
        case .string(let value):
            guard let actual = actual as? String else { return false }
            return FoundationModelsBenchText.isEqual(actual, value)
        case .integer(let value):
            return (actual as? NSNumber)?.doubleValue == Double(value)
        case .number(let value):
            guard let number = actual as? NSNumber else { return false }
            return abs(number.doubleValue - value) < 0.000_001
        case .boolean(let value):
            return (actual as? NSNumber)?.boolValue == value
        }
    }

    private static func isEqual(
        _ actual: FoundationModelsBenchJSONValue?,
        _ expected: FoundationModelsBenchJSONValue
    ) -> Bool {
        if case .string(let actual)? = actual, case .string(let expected) = expected {
            return actual.trimmingCharacters(in: .whitespacesAndNewlines) == expected
        }
        return actual == expected
    }

    private static func strings(from value: Any?) -> [String] {
        if let strings = value as? [String] {
            return strings
        }
        if let dictionaries = value as? [[String: Any]] {
            return dictionaries.flatMap { dictionary in
                dictionary.values.compactMap { $0 as? String }
            }
        }
        if let string = value as? String {
            return [string]
        }
        return []
    }

    private static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    private static func describe(_ value: Any?) -> String {
        value.map { String(describing: $0) } ?? "missing"
    }
}

extension [String] {
    fileprivate func containsOrderedSubsequence(_ expected: [String]) -> Bool {
        guard !expected.isEmpty else { return true }
        var expectedIndex = expected.startIndex
        for value in self where value == expected[expectedIndex] {
            expected.formIndex(after: &expectedIndex)
            if expectedIndex == expected.endIndex {
                return true
            }
        }
        return false
    }
}
