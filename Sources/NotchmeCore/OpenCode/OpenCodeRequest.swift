import Foundation

/// One HTTP call to the service.
public struct OpenCodeCall: Equatable, Sendable {
    public let method: String
    public let path: String
    public var body: JSON?

    public static func interrupt(session: String) -> OpenCodeCall {
        OpenCodeCall(method: "POST", path: "/api/session/\(session)/interrupt")
    }
}

/// A permission or a form that waits, and how the neutral reply of RelayAdapter goes back to the service.
public struct OpenCodeRequest: Equatable, Sendable {
    /// How a chosen label of one form field turns into its value.
    struct Field: Equatable, Sendable {
        var multi: Bool
        var values: [String: String]        // label -> value
    }

    public let id: String
    let path: String                        // ".../permission/<id>" or ".../form/<id>"
    var fields: [String: Field]? = nil      // by key; nil for a permission

    /// nil: nothing to send, and the prompt in the terminal stays.
    public func call(for reply: JSON?) -> OpenCodeCall? {
        if let fields {
            if reply?.first("decision") == "deny" { return OpenCodeCall(method: "DELETE", path: path) }
            guard let answers = reply?["answers"]?.object else { return nil }

            var answer: [String: JSON] = [:]

            for (key, chosen) in answers {
                // An optional field without an answer is left out.
                guard let field = fields[key], chosen.array?.isEmpty == false else { continue }

                // Text the user typed has no label: it is its own value.
                let values = (chosen.array ?? []).compactMap(\.string).map { JSON.string(field.values[$0] ?? $0) }
                answer[key] = field.multi ? .array(values) : values.first
            }

            return OpenCodeCall(method: "POST", path: path + "/reply", body: ["answer": .object(answer)])
        }

        let decisions = ["allow": "once", "always": "always", "deny": "reject"]
        guard let decision = reply?.first("decision").flatMap({ decisions[$0] }) else { return nil }

        var body: [String: JSON] = ["decision": .string(decision)]
        body["message"] = reply?["message"]

        return OpenCodeCall(method: "POST", path: path + "/reply", body: .object(body))
    }
}
