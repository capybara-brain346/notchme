import Foundation

/// The lines of the transcripts that carry usage. A line that does not fit is skipped.
enum UsageParsers {
    /// Claude repeats a message while it streams: the key is the same, so the last record wins.
    static func claude(_ line: Data) -> (key: String, record: UsageRecord)? {
        struct Line: Decodable {
            struct Message: Decodable {
                struct Usage: Decodable {
                    var input_tokens, output_tokens, cache_read_input_tokens, cache_creation_input_tokens: Int?
                }

                var id: String
                var usage: Usage
            }

            var sessionId, timestamp: String
            var requestId: String?
            var message: Message
        }

        guard let it: Line = decode(line, holding: #""usage""#), let date = date(it.timestamp) else { return nil }

        let usage = it.message.usage
        let tokens = (usage.input_tokens ?? 0) + (usage.output_tokens ?? 0)
            + (usage.cache_read_input_tokens ?? 0) + (usage.cache_creation_input_tokens ?? 0)

        return ("claude:\(it.message.id):\(it.requestId ?? "")",
                UsageRecord(source: "claude", session: "claude:\(it.sessionId)", date: date, tokens: tokens))
    }

    /// A fork copies entries into a new file: the key holds no file name, so a copy counts once.
    static func pi(_ line: Data, session: String) -> (key: String, record: UsageRecord)? {
        struct Line: Decodable {
            struct Message: Decodable {
                struct Usage: Decodable {
                    struct Cost: Decodable { var total: Double? }

                    var input, output, cacheRead, cacheWrite, totalTokens: Int?
                    var cost: Cost?
                }

                var usage: Usage
            }

            var id, timestamp: String
            var message: Message
        }

        guard let it: Line = decode(line, holding: #""usage""#), let date = date(it.timestamp) else { return nil }

        let usage = it.message.usage
        let sum = (usage.input ?? 0) + (usage.output ?? 0) + (usage.cacheRead ?? 0) + (usage.cacheWrite ?? 0)

        return ("pi:\(it.id):\(it.timestamp)",
                UsageRecord(source: "pi", session: session, date: date, tokens: usage.totalTokens ?? sum,
                            cost: usage.cost?.total ?? 0))
    }

    /// One "token_count" event of Codex. `total` adds up over the session, `last` is the newest turn.
    struct CodexCount {
        var date: Date
        var tokens: (total: Int, last: Int)?
        var limits: [LimitWindow: LimitReading]
    }

    static func codex(_ line: Data) -> CodexCount? {
        struct Line: Decodable {
            struct Payload: Decodable {
                struct Info: Decodable {
                    struct Usage: Decodable { var total_tokens: Int }

                    var total_token_usage, last_token_usage: Usage
                }

                struct Limits: Decodable {
                    struct Window: Decodable {
                        var used_percent: Double
                        var window_minutes: Int?
                        var resets_at: Double?
                    }

                    var limit_id: String?
                    var primary, secondary: Window?
                }

                var type: String
                var info: Info?
                var rate_limits: Limits?
            }

            var timestamp: String
            var payload: Payload
        }

        guard let it: Line = decode(line, holding: #""token_count""#), it.payload.type == "token_count",
              let date = date(it.timestamp) else { return nil }

        var limits: [LimitWindow: LimitReading] = [:]

        let rates = it.payload.rate_limits
        let plan = (rates?.limit_id ?? Config.codexLimitId) == Config.codexLimitId ? rates : nil

        // The length of a window says which one it is, not its place.
        for window in [plan?.primary, plan?.secondary].compactMap({ $0 }) {
            guard let kind = LimitWindow.allCases.first(where: { $0.minutes == window.window_minutes }),
                  let resets = window.resets_at else { continue }

            limits[kind] = LimitReading(usedPercent: window.used_percent, resetsAt: Date(timeIntervalSince1970: resets), readAt: date)
        }

        let tokens = it.payload.info.map { ($0.total_token_usage.total_tokens, $0.last_token_usage.total_tokens) }

        return CodexCount(date: date, tokens: tokens, limits: limits)
    }

    /// The marker is searched first: most lines carry no usage, and a JSON parse of each would be slow.
    private static func decode<T: Decodable>(_ line: Data, holding marker: String) -> T? {
        let found = line.withUnsafeBytes { bytes in
            marker.withCString { memmem(bytes.baseAddress, bytes.count, $0, strlen($0)) != nil }
        }

        return found ? try? JSONDecoder().decode(T.self, from: line) : nil
    }

    private static func date(_ text: String) -> Date? {
        (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text))
    }
}
