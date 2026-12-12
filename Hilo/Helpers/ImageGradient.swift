//
//  ImageGradient.swift
//  Hilo
//
//  Created by Cactu on 02-09-26.
//

import SwiftUI
import CoreImage.CIFilterBuiltins

struct ImageGradient: View {

    var image: UIImage?
    var count: Int = 3
    var animation: Animation? = .none

    var startPoint: UnitPoint = .top
    var endPoint: UnitPoint = .bottom
    var overlayOpacity: Double = 0.35
    var saturation: Double = 1.0

    var onFinished: ([Color]) -> () = { _ in }

    @State private var colors: [Color] = []

    var body: some View {

        Rectangle()
            .fill(
                LinearGradient(
                    colors: colors.isEmpty ? [AppColors.primary, AppColors.accent, AppColors.primaryStrong] : colors,
                    startPoint: startPoint,
                    endPoint: endPoint
                )
            )
            .saturation(saturation)
            .overlay {
                Color.black.opacity(overlayOpacity)
            }
            .task(id: image) {
                guard let image else {
                    colors = []
                    return
                }
                let result = await ImagePalette.shared.extract(from: image, count: count)
                guard !Task.isCancelled else { return }
                colors = result
                onFinished(result)
            }
    }
}

#Preview {
    ImageGradient()
}
