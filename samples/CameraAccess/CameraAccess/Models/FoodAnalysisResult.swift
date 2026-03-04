/*
 * Food Analysis Result Models
 *
 * Data structures for the Llama Vision API response and parsed food analysis results.
 */

import Foundation

// MARK: - Llama API Response

struct LlamaChatCompletionResponse: Decodable {
    struct Choice: Decodable {
        struct Message: Decodable {
            let content: String
        }
        let message: Message
    }
    let choices: [Choice]
}

// MARK: - Parsed Food Analysis Result

struct FoodAnalysisResult {
    let totalCalories: String
    let ingredients: [IngredientItem]
    let summary: String
    let rawResponse: String
}

struct IngredientItem: Identifiable {
    let id = UUID()
    let name: String
    let estimatedCalories: String
}
