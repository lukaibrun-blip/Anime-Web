//
//  SettingsView.swift
//  Anime Web
//

import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: BrowserState
    @Environment(\.dismiss) private var dismiss
    @State private var newSiteName = ""
    @State private var newSiteAddress = ""

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "—"
    }

    private func infoRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(Color(uiColor: .label))
                        .frame(width: 36, height: 36)
                        .background(Color(uiColor: .secondarySystemFill))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Voltar")

                Text("Ajustes")
                    .font(.headline)
                    .frame(maxWidth: .infinity)

                Button("Concluir") {
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .frame(height: 36)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    section("NAVEGAÇÃO") {
                        Toggle("Permitir JavaScript", isOn: $state.isJavaScriptEnabled)
                            .tint(Color.accentColor)
                            .modifier(SettingsCard())
                    }

                    section("BLOQUEIO DE ANÚNCIOS") {
                        VStack(alignment: .leading, spacing: 10) {
                            Toggle("Bloquear anúncios (melhor esforço)", isOn: $state.isAdBlockingEnabled)
                                .tint(Color.accentColor)
                                .modifier(SettingsCard())

                            Text("Regras locais podem não bloquear anúncios dentro de players de terceiros.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    section("SITES") {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(state.sites) { site in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(site.name)
                                            .font(.subheadline)
                                        Text(site.address)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    Button {
                                        state.removeSite(site)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundStyle(.red)
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(state.sites.count <= 1)
                                }
                            }

                            Button {
                                state.addSite(name: newSiteName, address: newSiteAddress)
                                newSiteName = ""
                                newSiteAddress = ""
                            } label: {
                                Label("Adicionar site", systemImage: "plus")
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(Color.accentColor)
                            .disabled(newSiteName.isEmpty || newSiteAddress.isEmpty)

                            TextField("Nome", text: $newSiteName)
                                .textFieldStyle(.roundedBorder)

                            TextField("https://exemplo.com", text: $newSiteAddress)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.URL)

                            Button("Restaurar sites padrão") {
                                state.resetSites()
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.secondary)
                            .font(.caption)
                        }
                        .modifier(SettingsCard())
                    }

                    section("PRIVACIDADE") {
                        Button {
                            state.clearSiteData()
                        } label: {
                            Text("Limpar cookies e dados do site")
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                        .modifier(SettingsCard())
                    }

                    section("SOBRE") {
                        VStack(alignment: .leading, spacing: 10) {
                            infoRow("Versão", value: appVersion)
                            infoRow("Bundle", value: bundleIdentifier)
                            infoRow("Bloqueio", value: AdBlocker.shared.rulesStatus)
                        }
                        .modifier(SettingsCard())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
        }
        .background(Color(uiColor: .systemBackground))
        .onChange(of: state.isJavaScriptEnabled) { _, _ in
            state.rebuildWebView()
        }
        .onChange(of: state.isAdBlockingEnabled) { _, _ in
            state.rebuildWebView()
        }
    }

    private func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SettingsCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14))
    }
}

#Preview {
    SettingsView(state: BrowserState())
}
