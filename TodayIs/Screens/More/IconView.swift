//
//  IconView.swift
//  TodayIs
//
//  Created by Thomas Prezioso Jr on 6/3/21.
//

import SwiftUI

struct IconView: View {
    @State private var selection = AppIconChoice.current
    @State private var isErrorPresented = false

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 16)], spacing: 20) {
                ForEach(AppIconChoice.allCases) { icon in
                    Button { pick(icon) } label: { label(icon) }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(icon == selection ? .isSelected : [])
                }
            }
            .padding()
        }
        .navigationTitle("App Icon")
        .alert("The icon couldn't be changed. Please try again.", isPresented: $isErrorPresented) {}
    }

    private func label(_ icon: AppIconChoice) -> some View {
        VStack(spacing: 8) {
            Image(icon.previewName)
                .resizable()
                .frame(width: 80, height: 80)
                .clipShape(.rect(cornerRadius: 18, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.primary.opacity(0.12))
                }
                .padding(5)
                .overlay {
                    if icon == selection {
                        RoundedRectangle(cornerRadius: 23, style: .continuous)
                            .strokeBorder(Color.accentColor, lineWidth: 3)
                    }
                }
                .accessibilityHidden(true)
            Text(icon.name)
                .font(.subheadline)
                .fontWeight(icon == selection ? .semibold : .regular)
        }
        .contentShape(.rect)
    }

    private func pick(_ icon: AppIconChoice) {
        guard icon != selection else { return }
        Task {
            do {
                try await UIApplication.shared.setAlternateIconName(icon.alternateName)
                selection = icon
            } catch {
                isErrorPresented = true
            }
        }
    }
}

#Preview {
    NavigationStack { IconView() }
}
