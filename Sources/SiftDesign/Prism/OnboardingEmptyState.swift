import SiftCore
import SwiftUI

public struct OnboardingEmptyState: View {
    let onScanMac: () -> Void
    let onChooseLocations: () -> Void
    let onEnablePhotos: () -> Void

    public init(
        onScanMac: @escaping () -> Void,
        onChooseLocations: @escaping () -> Void,
        onEnablePhotos: @escaping () -> Void
    ) {
        self.onScanMac = onScanMac
        self.onChooseLocations = onChooseLocations
        self.onEnablePhotos = onEnablePhotos
    }

    public var body: some View {
        VStack(spacing: 28) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 56, weight: .ultraLight))
                .foregroundStyle(PrismTheme.accentGradient)
                .shadow(color: PrismTheme.accentGlow, radius: 16, y: 4)
            VStack(spacing: 8) {
                Text(tr("Find files on this Mac", "Trouver des fichiers sur ce Mac"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(PrismTheme.textPrimary)
                Text(tr("Start by making a catalog of photos, video, and audio.\nEvery file stays where it is until you choose to move or copy it.", "Commencez par un catalogue de vos photos, vidéos et audio.\nChaque fichier reste où il est tant que vous ne choisissez pas de le déplacer ou de le copier."))
                    .font(.subheadline)
                    .foregroundStyle(PrismTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            VStack(spacing: 10) {
                Button(tr("Scan this Mac", "Scanner ce Mac"), action: onScanMac)
                    .buttonStyle(.borderedProminent)
                    .tint(PrismTheme.accent)
                    .prismClickable()
                HStack(spacing: 14) {
                    Button(tr("Choose folders", "Choisir des dossiers"), action: onChooseLocations)
                        .buttonStyle(.bordered)
                        .tint(PrismTheme.textSecondary)
                        .prismClickable()
                    Button(tr("Photos Library", "Photothèque"), action: onEnablePhotos)
                        .buttonStyle(.bordered)
                        .tint(PrismTheme.textSecondary)
                        .prismClickable()
                }
            }
        }
        .padding(48)
        .prismGlass(cornerRadius: 32, padding: 0)
    }
}
