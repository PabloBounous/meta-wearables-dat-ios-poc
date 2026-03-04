/*
 * Food Analysis Service
 *
 * Networking layer for the Meta Llama 3.2 Vision API.
 * Sends food images for analysis and returns estimated calories and ingredients.
 */

import Foundation
import UIKit

enum FoodAnalysisError: LocalizedError {
    case missingAPIKey
    case imageEncodingFailed
    case networkError(Error)
    case invalidResponse
    case apiError(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Llama API key is not configured. Set LLAMA_API_KEY in your Xcode scheme environment variables."
        case .imageEncodingFailed:
            return "Failed to encode the captured photo for analysis."
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .invalidResponse:
            return "Received an invalid response from the analysis service."
        case .apiError(let message):
            return "API error: \(message)"
        }
    }
}

class FoodAnalysisService {
    private let endpoint = URL(string: "https://api.llama.com/v1/chat/completions")!
    private let model = "Llama-3.2-11B-Vision-Instruct"
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    private func apiKey() throws -> String {
        if let key = Bundle.main.object(forInfoDictionaryKey: "LLAMA_API_KEY") as? String,
           !key.isEmpty, !key.hasPrefix("$") {
            return key
        }
        if let key = ProcessInfo.processInfo.environment["LLAMA_API_KEY"],
           !key.isEmpty {
            return key
        }
        throw FoodAnalysisError.missingAPIKey
    }

    func analyzeFood(image: UIImage) async throws -> FoodAnalysisResult {
        let key = try apiKey()

        guard let imageData = image.jpegData(compressionQuality: 0.8) else {
            throw FoodAnalysisError.imageEncodingFailed
        }
        let base64String = imageData.base64EncodedString()

        let requestBody: [String: Any] = [
            "model": model,
            "messages": [
                [
                    "role": "user",
                    "content": [
                        [
                            "type": "text",
                            "text": """
                            Analyze the food in this image. Provide:
                            1. A brief description of the food
                            2. Estimated total calories
                            3. A list of likely ingredients with estimated calories for each

                            Format your response exactly as:
                            SUMMARY: <brief description>
                            TOTAL_CALORIES: <number>
                            INGREDIENTS:
                            - <ingredient name>: <estimated calories> cal
                            - <ingredient name>: <estimated calories> cal
                            """
                        ],
                        [
                            "type": "image_url",
                            "image_url": [
                                "url": "data:image/jpeg;base64,\(base64String)"
                            ]
                        ]
                    ]
                ]
            ],
            "max_tokens": 1024
        ]

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        request.timeoutInterval = 30

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw FoodAnalysisError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FoodAnalysisError.invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw FoodAnalysisError.apiError("HTTP \(httpResponse.statusCode): \(body)")
        }

        let decoded = try JSONDecoder().decode(LlamaChatCompletionResponse.self, from: data)

        guard let content = decoded.choices.first?.message.content else {
            throw FoodAnalysisError.invalidResponse
        }

        return parseResponse(content)
    }

    // MARK: - Response Parsing

    private func parseResponse(_ content: String) -> FoodAnalysisResult {
        var summary = "Food analysis complete"
        if let range = content.range(of: "SUMMARY:") {
            let afterSummary = content[range.upperBound...]
            if let endOfLine = afterSummary.firstIndex(of: "\n") {
                summary = String(afterSummary[..<endOfLine]).trimmingCharacters(in: .whitespaces)
            } else {
                summary = String(afterSummary).trimmingCharacters(in: .whitespaces)
            }
        }

        var totalCalories = "Unknown"
        if let range = content.range(of: "TOTAL_CALORIES:") {
            let afterCal = content[range.upperBound...]
            if let endOfLine = afterCal.firstIndex(of: "\n") {
                totalCalories = String(afterCal[..<endOfLine]).trimmingCharacters(in: .whitespaces)
            } else {
                totalCalories = String(afterCal).trimmingCharacters(in: .whitespaces)
            }
        }

        var ingredients: [IngredientItem] = []
        if let range = content.range(of: "INGREDIENTS:") {
            let afterIngredients = String(content[range.upperBound...])
            let lines = afterIngredients.components(separatedBy: "\n")
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard trimmed.hasPrefix("-") else { continue }
                let itemText = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
                let parts = itemText.components(separatedBy: ":")
                if parts.count >= 2 {
                    let name = parts[0].trimmingCharacters(in: .whitespaces)
                    let calories = parts.dropFirst().joined(separator: ":").trimmingCharacters(in: .whitespaces)
                    ingredients.append(IngredientItem(name: name, estimatedCalories: calories))
                } else {
                    ingredients.append(IngredientItem(name: itemText, estimatedCalories: "Unknown"))
                }
            }
        }

        return FoodAnalysisResult(
            totalCalories: totalCalories,
            ingredients: ingredients,
            summary: summary,
            rawResponse: content
        )
    }
}
