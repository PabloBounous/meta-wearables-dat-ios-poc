/*
 * Food Analysis View Model
 *
 * Orchestrates the capture-analyze-display-speak flow for food analysis.
 * Captures a photo from the glasses via StreamSessionViewModel, analyzes it
 * on-device using Apple Vision, and manages the result display and speech output.
 */

import SwiftUI

enum FoodAnalysisState: Equatable {
    case idle
    case capturing
    case analyzing
    case completed
    case error(String)

    static func == (lhs: FoodAnalysisState, rhs: FoodAnalysisState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.capturing, .capturing), (.analyzing, .analyzing), (.completed, .completed):
            return true
        case (.error(let a), .error(let b)):
            return a == b
        default:
            return false
        }
    }
}

@MainActor
class FoodAnalysisViewModel: ObservableObject {
    @Published var state: FoodAnalysisState = .idle
    @Published var showResults: Bool = false
    @Published var analysisResult: FoodAnalysisResult?
    @Published var analyzedPhoto: UIImage?

    private let foodAnalysisService: FoodAnalysisService
    private let speechService: SpeechService

    init(
        foodAnalysisService: FoodAnalysisService = FoodAnalysisService(),
        speechService: SpeechService = SpeechService()
    ) {
        self.foodAnalysisService = foodAnalysisService
        self.speechService = speechService
    }

    var isAnalyzing: Bool {
        state == .capturing || state == .analyzing
    }

    var statusMessage: String {
        switch state {
        case .idle:
            return ""
        case .capturing:
            return "Capturing photo from glasses..."
        case .analyzing:
            return "Analyzing food on-device..."
        case .completed:
            return "Analysis complete"
        case .error(let message):
            return message
        }
    }

    var hasError: Bool {
        if case .error = state { return true }
        return false
    }

    /// Main entry point: capture photo from glasses, then analyze with Apple Vision
    func analyzeFood(from streamViewModel: StreamSessionViewModel) async {
        state = .capturing

        // Suppress the default photo preview sheet
        streamViewModel.suppressPhotoPreview = true

        // Capture a photo via the DAT SDK
        streamViewModel.capturePhoto()

        // Wait for the photo to arrive
        let photo = await waitForPhoto(from: streamViewModel)

        // Reset suppression
        streamViewModel.suppressPhotoPreview = false

        guard let capturedImage = photo else {
            state = .error("Failed to capture photo from glasses. Please try again.")
            return
        }

        analyzedPhoto = capturedImage
        state = .analyzing

        do {
            let result = try await foodAnalysisService.analyzeFood(image: capturedImage)
            analysisResult = result
            state = .completed
            showResults = true
            speakResults(result)
        } catch {
            state = .error(error.localizedDescription)
        }
    }

    /// Poll StreamSessionViewModel for the captured photo with timeout
    private func waitForPhoto(from streamViewModel: StreamSessionViewModel) async -> UIImage? {
        let maxAttempts = 100 // 100 * 100ms = 10 seconds
        for _ in 0..<maxAttempts {
            if let photo = streamViewModel.capturedPhoto {
                streamViewModel.dismissPhotoPreview()
                return photo
            }
            try? await Task.sleep(nanoseconds: 100_000_000) // 100ms
        }
        return nil
    }

    func speakResults(_ result: FoodAnalysisResult) {
        var spokenText = "\(result.summary). "
        spokenText += "Estimated total calories: \(result.totalCalories). "

        if !result.ingredients.isEmpty {
            spokenText += "Ingredients include: "
            let ingredientNames = result.ingredients.prefix(5).map { $0.name }
            spokenText += ingredientNames.joined(separator: ", ")
            spokenText += "."
        }

        speechService.speak(spokenText)
    }

    func stopSpeaking() {
        speechService.stop()
    }

    func dismiss() {
        showResults = false
        analysisResult = nil
        analyzedPhoto = nil
        state = .idle
        speechService.stop()
    }
}
