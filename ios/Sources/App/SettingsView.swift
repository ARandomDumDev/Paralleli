// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var vm: VMController
    @ObservedObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var showDriverMediaImporter = false

    private var running: Bool { vm.phase == .running }
    private var canChangeDriverMedia: Bool {
        vm.phase != .running && vm.phase != .starting && vm.phase != .unpacking
    }
    private var isoType: UTType { UTType(filenameExtension: "iso") ?? .item }

    var body: some View {
        NavigationStack {
            Form {
                display
                machine
                network
                input
                general
                about
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $showDriverMediaImporter, allowedContentTypes: [isoType]) { result in
                if case .success(let url) = result { vm.importNetworkDriverMedia(from: url) }
            }
            .alert("Network driver setup failed", isPresented: Binding(
                get: { vm.importError != nil },
                set: { if !$0 { vm.importError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(vm.importError ?? "")
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var display: some View {
        Section {
            Picker("Resolution", selection: $settings.resolution) {
                ForEach(ResolutionPreset.allCases) { preset in
                    Text(preset.title).tag(preset)
                }
            }
            Picker("Picture", selection: $settings.fit) {
                ForEach(DisplayFit.allCases) { fit in
                    Text(fit.title).tag(fit)
                }
            }
            if let plan = vm.plan {
                LabeledContent("Windows will use", value: plan.label)
            }
            Picker("Orientation", selection: $settings.orientation) {
                ForEach(OrientationLock.allCases) { lock in
                    Text(lock.title).tag(lock)
                }
            }
            Toggle("Crisp pixels", isOn: $settings.sharpPixels)
            Toggle("Limit to 30 frames a second", isOn: $settings.limitTo30)
            Toggle("Show frame rate", isOn: $settings.showStats)
        } header: {
            Text("Display")
        } footer: {
            Text(running
                 ? "Resolution and picture shape are set when Windows starts. Changes apply the next time it starts."
                 : "Windows draws everything on the processor, so fewer pixels is faster. Fast suits most things; raise the scale in Windows display settings if text looks small.")
        }
    }

    private var machine: some View {
        Section {
            Picker("Memory", selection: $settings.ramMB) {
                Text("Automatic").tag(0)
                Text("2 GB").tag(2048)
                Text("3 GB").tag(3072)
                Text("4 GB").tag(4096)
                Text("4.5 GB").tag(4608)
            }
            Picker("Processor cores", selection: $settings.cores) {
                Text("2").tag(2)
                Text("4").tag(4)
                Text("6").tag(6)
            }
            if running {
                LabeledContent("Running with", value: "\(vm.configuredRamMB) MB, \(vm.configuredCores) cores")
            }
        } header: {
            Text("Machine")
        } footer: {
            Text("Automatic gives Windows as much memory as the device can spare. Applies the next time Windows starts.")
        }
    }

    private var network: some View {
        Section {
            LabeledContent("Driver disc", value: vm.hasDriverMedia ? "Ready" : "Not added")
            if vm.hasDriverMedia {
                Toggle("Attach driver disc on next start", isOn: $settings.mountDriverMediaNextStart)
                    .disabled(!canChangeDriverMedia)
            }
            if vm.downloadingDriverMedia {
                VStack(alignment: .leading, spacing: 8) {
                    if let progress = vm.driverDownloadProgress {
                        ProgressView(value: progress)
                    } else {
                        ProgressView()
                    }
                    HStack {
                        Text("Downloading Windows guest tools")
                        Spacer()
                        if vm.driverDownloadTotalBytes > 0 {
                            Text("\(ByteCountFormatter.string(fromByteCount: vm.driverDownloadBytes, countStyle: .file)) of \(ByteCountFormatter.string(fromByteCount: vm.driverDownloadTotalBytes, countStyle: .file))")
                                .foregroundStyle(.secondary)
                        } else if vm.driverDownloadBytes > 0 {
                            Text(ByteCountFormatter.string(fromByteCount: vm.driverDownloadBytes, countStyle: .file))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .font(.footnote)
                    Button("Cancel download", role: .cancel) {
                        vm.cancelNetworkDriverDownload()
                    }
                }
            }
            Button(vm.downloadingDriverMedia ? "Downloading…" : "Download Windows guest tools") {
                vm.downloadNetworkDriverMedia()
            }
            .disabled(!canChangeDriverMedia || vm.downloadingDriverMedia || vm.importingDriverMedia)
            Button(vm.importingDriverMedia ? "Importing…" :
                    vm.hasDriverMedia ? "Replace from Files" : "Import ISO from Files") {
                showDriverMediaImporter = true
            }
            .disabled(!canChangeDriverMedia || vm.importingDriverMedia || vm.downloadingDriverMedia)
            if vm.hasDriverMedia {
                Button("Remove driver disc", role: .destructive) {
                    vm.removeNetworkDriverMedia()
                }
                .disabled(!canChangeDriverMedia || vm.importingDriverMedia || vm.downloadingDriverMedia)
            }
        } header: {
            Text("Network")
        } footer: {
            Text("Windows uses a virtual Ethernet adapter and the device’s current internet connection. Download UTM's Windows guest tools ISO here or import a driver ISO from Files. The driver CD is normally disconnected to keep UEFI startup reliable. Turn on “Attach driver disc on next start” for one boot to install NetKVM from Device Manager; the option resets automatically. If firmware hangs, start Windows again without the disc.")
        }
    }

    private var input: some View {
        Section("Input") {
            Picker("Screen works as", selection: $settings.touchMode) {
                ForEach(TouchMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Trackpad speed")
                Slider(value: $settings.pointerSpeed, in: 0.5...2.0)
            }
            Toggle("Natural scrolling", isOn: $settings.naturalScroll)
            Toggle("Haptics", isOn: $settings.haptics)
        }
    }

    private var general: some View {
        Section {
            Toggle("Start Windows when the app opens", isOn: $settings.autoStart)
            Toggle("Open links from Windows in Safari", isOn: $settings.guestLinksInSafari)
            Toggle("Write diagnostics to Files", isOn: $settings.diagnostics)
        } header: {
            Text("General")
        } footer: {
            Text("The Shared folder in Files › Caterpillar is reachable from Windows at http://10.0.2.4/. Diagnostics keeps boot_status.txt and a screenshot of the first minutes in the Caterpillar folder.")
        }
    }

    private var about: some View {
        Section {
            LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
            LabeledContent("JIT", value: vm.jitStatus)
            NavigationLink("Licences") { LicencesView() }
        } header: {
            Text("About")
        } footer: {
            Text("Caterpillar is free software under the GNU GPL, version 2 or later. It is a fork of WindowsiOS by Ammaar Reshi. Windows is a trademark of Microsoft; Caterpillar is not affiliated with or endorsed by Microsoft.")
        }
    }
}

struct LicencesView: View {
    private var text: String {
        var parts: [String] = []
        for name in ["THIRD_PARTY_NOTICES", "edk2-licenses"] {
            for ext in ["md", "txt"] {
                if let url = Bundle.main.url(forResource: name, withExtension: ext),
                   let body = try? String(contentsOf: url, encoding: .utf8) {
                    parts.append(body)
                }
            }
        }
        return parts.isEmpty ? "See THIRD_PARTY_NOTICES.md in the source repository." : parts.joined(separator: "\n\n")
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .textSelection(.enabled)
        }
        .navigationTitle("Licences")
        .navigationBarTitleDisplayMode(.inline)
    }
}
