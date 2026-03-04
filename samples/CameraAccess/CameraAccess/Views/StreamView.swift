/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 * All rights reserved.
 *
 * This source code is licensed under the license found in the
 * LICENSE file in the root directory of this source tree.
 */

//
// StreamView.swift
//
// Main UI for video streaming from Meta wearable devices using the DAT SDK.
// This view demonstrates the complete streaming API: video streaming with real-time display, photo capture,
// and error handling.
//

import MWDATCore
import SwiftUI

struct StreamView: View {
  @ObservedObject var viewModel: StreamSessionViewModel
  @ObservedObject var wearablesVM: WearablesViewModel
  @StateObject private var foodAnalysisVM = FoodAnalysisViewModel()

  var body: some View {
    ZStack {
      // Black background for letterboxing/pillarboxing
      Color.black
        .edgesIgnoringSafeArea(.all)

      // Video backdrop
      if let videoFrame = viewModel.currentVideoFrame, viewModel.hasReceivedFirstFrame {
        GeometryReader { geometry in
          Image(uiImage: videoFrame)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .edgesIgnoringSafeArea(.all)
      } else {
        ProgressView()
          .scaleEffect(1.5)
          .foregroundColor(.white)
      }

      // Analyzing overlay
      if foodAnalysisVM.isAnalyzing {
        AnalyzingOverlayView(statusMessage: foodAnalysisVM.statusMessage)
      }

      // Bottom controls layer
      VStack {
        Spacer()
        ControlsView(viewModel: viewModel, foodAnalysisVM: foodAnalysisVM)
      }
      .padding(.all, 24)
    }
    .onDisappear {
      Task {
        if viewModel.streamingStatus != .stopped {
          await viewModel.stopSession()
        }
      }
    }
    // Show captured photos from DAT SDK in a preview sheet
    .sheet(isPresented: $viewModel.showPhotoPreview) {
      if let photo = viewModel.capturedPhoto {
        PhotoPreviewView(
          photo: photo,
          onDismiss: {
            viewModel.dismissPhotoPreview()
          }
        )
      }
    }
    // Show food analysis results
    .sheet(isPresented: $foodAnalysisVM.showResults) {
      FoodAnalysisResultView(
        viewModel: foodAnalysisVM,
        onDismiss: {
          foodAnalysisVM.dismiss()
        }
      )
    }
    // Food analysis error alert
    .alert("Analysis Error", isPresented: Binding(
      get: { foodAnalysisVM.hasError },
      set: { if !$0 { foodAnalysisVM.dismiss() } }
    )) {
      Button("OK") { foodAnalysisVM.dismiss() }
    } message: {
      Text(foodAnalysisVM.statusMessage)
    }
  }
}

// Extracted controls for clarity
struct ControlsView: View {
  @ObservedObject var viewModel: StreamSessionViewModel
  @ObservedObject var foodAnalysisVM: FoodAnalysisViewModel

  var body: some View {
    // Controls row
    HStack(spacing: 8) {
      CustomButton(
        title: "Stop streaming",
        style: .destructive,
        isDisabled: false
      ) {
        Task {
          await viewModel.stopSession()
        }
      }

      // Food analysis button
      CircleButton(icon: "fork.knife", text: "Food") {
        Task {
          await foodAnalysisVM.analyzeFood(from: viewModel)
        }
      }
      .disabled(foodAnalysisVM.isAnalyzing)
      .opacity(foodAnalysisVM.isAnalyzing ? 0.6 : 1.0)

      // Photo button
      CircleButton(icon: "camera.fill", text: nil) {
        viewModel.capturePhoto()
      }
    }
  }
}
