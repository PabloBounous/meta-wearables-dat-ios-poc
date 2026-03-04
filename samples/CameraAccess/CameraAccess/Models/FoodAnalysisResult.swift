/*
 * Food Analysis Result Models
 *
 * Data structures for the parsed food analysis results from Apple Vision classification.
 */

import Foundation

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
