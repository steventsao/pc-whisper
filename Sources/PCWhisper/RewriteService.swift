import Foundation
import FoundationModels

enum RewriteService {
    enum Provider: String, CaseIterable, Identifiable {
        case apple = "On-device Apple"
        case openRouter = "OpenRouter"
        var id: String { rawValue }
    }

    enum Tone: String, CaseIterable, Identifiable {
        case professional = "Professional"
        case warm = "Warm"
        case concise = "Concise"
        case firm = "Firm but respectful"
        var id: String { rawValue }
    }

    struct Result {
        let text: String
        let source: String
    }

    static func rewrite(
        _ input: String,
        tone: Tone,
        provider: Provider = .apple,
        apiKey: String = "",
        openRouterModel: String = OpenRouterService.Model.recommended.id
    ) async throws -> Result {
        if provider == .openRouter {
            let text = try await OpenRouterService.rewrite(
                input,
                tone: tone,
                apiKey: apiKey,
                model: openRouterModel
            )
            return Result(text: clean(text), source: displayName(for: openRouterModel))
        }
        if SystemLanguageModel.default.availability == .available {
            let model = SystemLanguageModel(
                useCase: .general,
                guardrails: .permissiveContentTransformations
            )
            let session = LanguageModelSession(
                model: model,
                instructions: """
                You are an expert workplace communications editor. Rewrite raw dictation into a message that is safe to send at work. Preserve the concrete facts, requests, deadlines, and legitimate boundaries. Remove profanity, insults, threats, discriminatory language, sarcasm, and personal attacks. Do not invent facts, apologies, greetings, names, or promises. Keep the speaker's intent and make disagreement clear but constructive. Return only the rewritten message.
                """
            )
            let response = try await session.respond(to: "Rewrite this in a \(tone.rawValue.lowercased()) tone:\n\n\(input)")
            let text = clean(response.content)
            if !text.isEmpty && !looksLikeRefusal(text) {
                return Result(text: text, source: "Apple Intelligence")
            }
        }
        return Result(text: fallbackRewrite(input, tone: tone), source: "offline safe-mode")
    }

    static func looksLikeRefusal(_ text: String) -> Bool {
        let normalized = text.lowercased()
        return [
            "cannot rewrite", "can't rewrite", "unable to rewrite",
            "cannot assist", "can't assist", "contains profanity",
            "inappropriate language"
        ].contains(where: normalized.contains)
    }

    static func fallbackRewrite(_ input: String, tone: Tone) -> String {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let replacements: [(String, String)] = [
            (#"(?i)\bbullshit\b"#, "not supported by the facts"),
            (#"(?i)\bfuck(?:ing|ed|er|s)?\b"#, "seriously"),
            (#"(?i)\bshit(?:ty)?\b"#, "problematic"),
            (#"(?i)\bidiot(?:ic)?\b"#, "poorly considered"),
            (#"(?i)\bstupid\b"#, "unhelpful"),
            (#"(?i)\bdumb\b"#, "unclear"),
            (#"(?i)\basshole\b"#, "unprofessional colleague"),
            (#"(?i)\bi hate\b"#, "I have serious concerns about"),
            (#"(?i)\bshut up\b"#, "please let me finish"),
            (#"(?i)\bgo to hell\b"#, "please reconsider your approach"),
            (#"(?i)\byou always\b"#, "I have repeatedly observed that you"),
            (#"(?i)\byou never\b"#, "I have not yet seen you")
        ]
        for (pattern, replacement) in replacements {
            text = text.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        text = text.replacingOccurrences(of: #"[!?]{2,}"#, with: ".", options: .regularExpression)
        text = text.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)

        if let first = text.first { text.replaceSubrange(text.startIndex...text.startIndex, with: String(first).uppercased()) }
        if !text.hasSuffix(".") && !text.hasSuffix("?") { text += "." }
        if tone == .warm { text += " I’d appreciate your help finding a constructive path forward." }
        if tone == .firm { text += " Please address this directly and confirm the next steps." }
        return text
    }

    private static func clean(_ text: String) -> String {
        text.trimmingCharacters(in: CharacterSet(charactersIn: " \n\t\"") )
    }

    private static func displayName(for modelID: String) -> String {
        OpenRouterService.Model.choices.first(where: { $0.id == modelID })?.name
            .replacingOccurrences(of: " — recommended", with: "")
            ?? modelID
    }
}
