/*
 * Analyzing Overlay View
 *
 * Translucent overlay displayed on the stream while food analysis is in progress.
 */

import SwiftUI

struct AnalyzingOverlayView: View {
    let statusMessage: String

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .edgesIgnoringSafeArea(.all)

            VStack(spacing: 16) {
                ProgressView()
                    .scaleEffect(1.5)
                    .tint(.white)

                Text(statusMessage)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
            .background(Color.black.opacity(0.7))
            .cornerRadius(16)
        }
    }
}
