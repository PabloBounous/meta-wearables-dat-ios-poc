/*
 * Food Analysis Service
 *
 * On-device food analysis using Apple's Vision framework.
 * Uses VNClassifyImageRequest to identify food items and estimate nutritional content.
 * No network connection or API key required — runs entirely on-device.
 */

import Foundation
import UIKit
import Vision

enum FoodAnalysisError: LocalizedError {
    case imageEncodingFailed
    case classificationFailed(String)
    case noFoodDetected

    var errorDescription: String? {
        switch self {
        case .imageEncodingFailed:
            return "Failed to process the captured photo for analysis."
        case .classificationFailed(let detail):
            return "Image classification failed: \(detail)"
        case .noFoodDetected:
            return "No food items were detected in the image. Please try again with food in view."
        }
    }
}

class FoodAnalysisService {

    init() {}

    func analyzeFood(image: UIImage) async throws -> FoodAnalysisResult {
        guard let cgImage = image.cgImage else {
            throw FoodAnalysisError.imageEncodingFailed
        }

        #if targetEnvironment(simulator)
        // VNClassifyImageRequest requires Neural Engine / GPU which is unavailable on the simulator.
        // Return mock results so the full UI flow can be tested.
        return mockResult()
        #else
        let classifications = try await classifyImage(cgImage)

        // Filter to food-related classifications with meaningful confidence
        let foodItems = filterFoodClassifications(classifications)

        guard !foodItems.isEmpty else {
            throw FoodAnalysisError.noFoodDetected
        }

        return buildResult(from: foodItems)
        #endif
    }

    // MARK: - Simulator Mock

    #if targetEnvironment(simulator)
    private func mockResult() -> FoodAnalysisResult {
        FoodAnalysisResult(
            totalCalories: "450",
            ingredients: [
                IngredientItem(name: "Grilled Chicken (85% match)", estimatedCalories: "200 cal"),
                IngredientItem(name: "Rice (72% match)", estimatedCalories: "150 cal"),
                IngredientItem(name: "Vegetables (60% match)", estimatedCalories: "50 cal"),
                IngredientItem(name: "Sauce (45% match)", estimatedCalories: "50 cal"),
            ],
            summary: "Detected: Grilled Chicken Plate. (Simulated — Vision requires a physical device.)",
            rawResponse: "simulator_mock_response"
        )
    }
    #endif

    // MARK: - Vision Classification

    private func classifyImage(_ cgImage: CGImage) async throws -> [VNClassificationObservation] {
        // Run Vision classification off the main thread to avoid blocking UI
        try await Task.detached {
            let request = VNClassifyImageRequest()
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

            do {
                try handler.perform([request])
            } catch {
                throw FoodAnalysisError.classificationFailed(error.localizedDescription)
            }

            guard let results = request.results else {
                throw FoodAnalysisError.classificationFailed("No results returned")
            }

            return results
        }.value
    }

    // MARK: - Food Filtering

    /// Filter Vision classifications to food-related labels above confidence threshold
    private func filterFoodClassifications(_ observations: [VNClassificationObservation]) -> [VNClassificationObservation] {
        // Food-related keyword patterns from Vision's taxonomy
        let foodKeywords = [
            "food", "fruit", "vegetable", "meat", "bread", "cake", "pizza", "salad",
            "sandwich", "soup", "rice", "pasta", "noodle", "egg", "cheese", "butter",
            "milk", "juice", "coffee", "tea", "wine", "beer", "cookie", "pie",
            "ice cream", "chocolate", "candy", "cereal", "grain", "nut", "seed",
            "fish", "seafood", "chicken", "pork", "beef", "steak", "sushi",
            "taco", "burrito", "burger", "hot dog", "fries", "potato", "corn",
            "tomato", "apple", "banana", "orange", "grape", "berry", "lemon",
            "avocado", "onion", "pepper", "mushroom", "broccoli", "carrot",
            "lettuce", "cucumber", "bean", "pea", "tofu", "yogurt", "honey",
            "sauce", "dressing", "oil", "sugar", "flour", "dough", "waffle",
            "pancake", "donut", "muffin", "croissant", "bagel", "pretzel",
            "popcorn", "chip", "cracker", "drink", "beverage", "smoothie",
            "meal", "dish", "plate", "bowl", "dessert", "snack", "breakfast",
            "lunch", "dinner", "baked", "fried", "grilled", "roasted",
        ]

        let minimumConfidence: Float = 0.01

        return observations.filter { observation in
            let label = observation.identifier.lowercased()
            let confidence = observation.confidence

            guard confidence >= minimumConfidence else { return false }

            return foodKeywords.contains { keyword in
                label.contains(keyword)
            }
        }
    }

    // MARK: - Result Building

    /// Build a FoodAnalysisResult from classified food observations with estimated calories
    private func buildResult(from foodItems: [VNClassificationObservation]) -> FoodAnalysisResult {
        // Take the top items sorted by confidence
        let topItems = foodItems
            .sorted { $0.confidence > $1.confidence }
            .prefix(8)

        // Build ingredient list with calorie estimates from lookup table
        var ingredients: [IngredientItem] = []
        var totalEstimatedCalories = 0

        for observation in topItems {
            let name = formatLabel(observation.identifier)
            let calories = estimateCalories(for: observation.identifier)
            let confidencePercent = Int(observation.confidence * 100)

            ingredients.append(IngredientItem(
                name: "\(name) (\(confidencePercent)% match)",
                estimatedCalories: "\(calories) cal"
            ))

            totalEstimatedCalories += calories
        }

        // Build summary from top classification
        let topLabel = formatLabel(foodItems.first?.identifier ?? "food")
        let summary = "Detected: \(topLabel). Analysis based on Apple Vision on-device classification."

        return FoodAnalysisResult(
            totalCalories: "\(totalEstimatedCalories)",
            ingredients: ingredients,
            summary: summary,
            rawResponse: foodItems.map { "\($0.identifier): \(String(format: "%.2f", $0.confidence))" }.joined(separator: "\n")
        )
    }

    /// Convert Vision label identifiers to readable names
    private func formatLabel(_ identifier: String) -> String {
        identifier
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }

    /// Rough calorie estimates per typical serving for common food categories
    private func estimateCalories(for identifier: String) -> Int {
        let label = identifier.lowercased()

        // Calorie lookup table by food category (per typical serving)
        let calorieMap: [(keywords: [String], calories: Int)] = [
            // Fruits (~60-100 cal)
            (["apple", "banana", "orange", "grape", "berry", "strawberry", "blueberry", "pear", "peach", "plum", "cherry", "mango", "pineapple", "watermelon", "melon", "kiwi"], 80),
            (["avocado"], 240),
            (["lemon", "lime"], 20),

            // Vegetables (~25-50 cal)
            (["salad", "lettuce", "cucumber", "celery", "spinach"], 25),
            (["broccoli", "carrot", "tomato", "pepper", "onion", "mushroom", "cauliflower", "cabbage", "bean", "pea", "corn", "asparagus", "zucchini"], 40),
            (["potato", "sweet potato"], 160),

            // Grains & Bread (~100-250 cal)
            (["bread", "toast", "bagel", "roll", "bun"], 150),
            (["rice"], 200),
            (["pasta", "noodle", "spaghetti"], 220),
            (["cereal", "oatmeal", "granola"], 150),
            (["pancake", "waffle", "crepe"], 180),
            (["croissant", "pastry", "danish"], 250),

            // Proteins (~150-300 cal)
            (["chicken"], 200),
            (["beef", "steak"], 300),
            (["pork", "ham", "bacon"], 250),
            (["fish", "salmon", "tuna", "seafood", "shrimp"], 200),
            (["egg"], 90),
            (["tofu"], 80),

            // Dairy (~100-200 cal)
            (["cheese"], 120),
            (["yogurt"], 100),
            (["milk"], 120),
            (["butter"], 100),
            (["ice cream"], 250),

            // Prepared foods (~200-500 cal)
            (["pizza"], 300),
            (["burger", "hamburger"], 400),
            (["sandwich"], 350),
            (["hot dog"], 300),
            (["taco", "burrito"], 350),
            (["sushi"], 200),
            (["soup"], 150),
            (["fries", "french fries"], 350),

            // Snacks & Sweets (~100-300 cal)
            (["cookie"], 150),
            (["cake"], 300),
            (["pie"], 350),
            (["donut", "doughnut"], 250),
            (["muffin"], 300),
            (["chocolate"], 200),
            (["candy"], 150),
            (["chip", "chips", "crisp"], 200),
            (["popcorn"], 100),
            (["pretzel", "cracker"], 120),
            (["nut", "almond", "peanut", "walnut"], 170),

            // Beverages (~0-150 cal)
            (["coffee"], 5),
            (["tea"], 2),
            (["juice"], 120),
            (["smoothie"], 200),
            (["soda", "cola"], 140),
            (["wine"], 125),
            (["beer"], 150),
            (["water"], 0),

            // Condiments & Sauces (~30-100 cal)
            (["sauce", "ketchup", "mustard", "dressing"], 50),
            (["honey", "syrup", "jam"], 60),
            (["oil", "olive oil"], 120),
        ]

        for entry in calorieMap {
            for keyword in entry.keywords {
                if label.contains(keyword) {
                    return entry.calories
                }
            }
        }

        // Default estimate for unrecognized food items
        return 150
    }
}
