/*
 * Food Analysis Result View
 *
 * Displays the food analysis results in a sheet: analyzed photo, estimated calories,
 * summary, ingredient list, and speech playback controls.
 */

import SwiftUI

struct FoodAnalysisResultView: View {
    @ObservedObject var viewModel: FoodAnalysisViewModel
    let onDismiss: () -> Void

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    // Analyzed photo thumbnail
                    if let photo = viewModel.analyzedPhoto {
                        Image(uiImage: photo)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 200)
                            .cornerRadius(12)
                            .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                    }

                    // Total calories card
                    CardView {
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "flame.fill")
                                    .foregroundColor(.orange)
                                    .font(.system(size: 24))
                                Text("Estimated Calories")
                                    .font(.system(size: 15, weight: .semibold))
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 16)

                            Text(viewModel.analysisResult?.totalCalories ?? "--")
                                .font(.system(size: 48, weight: .bold))
                                .foregroundColor(.primary)
                                .padding(.bottom, 16)
                        }
                    }

                    // Summary card
                    if let summary = viewModel.analysisResult?.summary {
                        CardView {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Image(systemName: "doc.text")
                                        .foregroundColor(.blue)
                                    Text("Summary")
                                        .font(.system(size: 15, weight: .semibold))
                                }

                                Text(summary)
                                    .font(.system(size: 15))
                                    .foregroundColor(.secondary)
                            }
                            .padding(16)
                        }
                    }

                    // Ingredients card
                    if let ingredients = viewModel.analysisResult?.ingredients, !ingredients.isEmpty {
                        CardView {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack {
                                    Image(systemName: "list.bullet")
                                        .foregroundColor(.green)
                                    Text("Ingredients")
                                        .font(.system(size: 15, weight: .semibold))
                                }

                                ForEach(ingredients) { item in
                                    HStack {
                                        Text(item.name)
                                            .font(.system(size: 15))
                                        Spacer()
                                        Text(item.estimatedCalories)
                                            .font(.system(size: 15))
                                            .foregroundColor(.secondary)
                                    }

                                    if item.id != ingredients.last?.id {
                                        Divider()
                                    }
                                }
                            }
                            .padding(16)
                        }
                    }

                    // Speech controls
                    HStack(spacing: 12) {
                        CircleButton(icon: "speaker.wave.2.fill", text: "Replay") {
                            if let result = viewModel.analysisResult {
                                viewModel.speakResults(result)
                            }
                        }

                        CircleButton(icon: "speaker.slash.fill", text: "Stop") {
                            viewModel.stopSpeaking()
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(24)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Food Analysis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onDismiss()
                    }
                }
            }
        }
    }
}
