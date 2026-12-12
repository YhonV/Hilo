//
//  BasicStatisticCard.swift
//  Hilo
//
//  Created by Cactu on 10-09-26.
//

import SwiftUI

struct BasicStatisticCard: View {
    let value: Int
    let title: String

    private var formattedValue: String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .autoupdatingCurrent
        return formatter.string(from: NSNumber(value: value)) ?? "0"
    }
    
    var body: some View {
        VStack(spacing: 6) {
            Text(formattedValue)
                .foregroundStyle(.primary)
                .font(.system(.title, design: .default))
                .fontWeight(.semibold)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(height: 30, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 78)
    }
}
