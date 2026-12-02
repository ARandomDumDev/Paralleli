// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI
import UniformTypeIdentifiers

/// The screen before Windows starts: a compact control desk for the virtual machine.
struct HomeView: View {
    @ObservedObject var vm: VMController
    @ObservedObject var settings: AppSettings

    @State private var showSettings = false
    @State private var showImporter = false
    @State private var showGuide = false

    private var machineState: String {
        if !vm.hasDisk { return "ADD A BOOT DISK" }
        if !vm.hasFirmware { return "FIRMWARE MISSING" }
        if !vm.jitLive && !vm.isSimulator { return "JIT REQUIRED" }
        return "READY TO START"
    }

    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    rule.padding(.top, 22)
                    introduction.padding(.top, 26)
                    bootDisk.padding(.top, 25)
                    systemCheck.padding(.top, 28)
                    startArea.padding(.top, 26)
                    footnote.padding(.top, 22)
                }
                .frame(maxWidth: 680, alignment: .leading)
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 30)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showSettings) { SettingsView(vm: vm, settings: settings) }
        .sheet(isPresented: $showGuide) { GuideView() }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.item]) { result in
            if case .success(let url) = result { vm.importDisk(from: url) }
        }
        .alert("Could not import", isPresented: Binding(get: { vm.importError != nil }, set: { if !$0 { vm.importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(vm.importError ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ParallelMark(size: 38)
            VStack(alignment: .leading, spacing: 3) {
                Text("PARALLELI")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(.white)
                Text("MOBILE VIRTUALIZATION")
                    .font(.system(size: 9, weight: .medium))
                    .tracking(1.1)
                    .foregroundStyle(Palette.secondaryText)
            }
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Palette.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Rectangle().fill(Palette.accent).frame(width: 16, height: 2)
                Text("MACHINE / 01")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Palette.accent)
            }
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Windows 11")
                        .font(.system(size: 36, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                    Text("ARM64  ·  PERSONAL MACHINE")
                        .font(.system(size: 10, weight: .medium))
                        .tracking(0.7)
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer(minLength: 0)
                HStack(spacing: 7) {
                    Circle()
                        .fill(vm.canStart && (vm.jitLive || vm.isSimulator) ? Palette.ready : Palette.accent)
                        .frame(width: 7, height: 7)
                    Text(machineState)
                        .font(.system(size: 9, weight: .semibold))
                        .tracking(0.35)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .overlay(Capsule().stroke(Palette.hairline, lineWidth: 1))
                .padding(.bottom, 2)
            }
        }
    }

    private var bootDisk: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                Text("BOOT DISK")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(Palette.secondaryText)
                Spacer()
                Text("IMG  /  HVSPARSE")
                    .font(.system(size: 9, weight: .medium))
                    .tracking(0.5)
                    .foregroundStyle(Palette.secondaryText.opacity(0.8))
            }
            rule
            HStack(spacing: 13) {
                Image(systemName: vm.hasDisk ? "externaldrive.fill" : "externaldrive")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(vm.hasDisk ? Palette.ready : Palette.accent)
                    .frame(width: 42, height: 42)
                    .background(Palette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(vm.hasDisk ? vm.diskFileName : "No disk image selected")
                        .font(.system(size: 15, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(vm.hasDisk ? vm.diskDescription : "Windows 11 ARM64 · .img or .hvsparse")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(Palette.secondaryText)
                }
                Spacer(minLength: 4)
                Button(vm.hasDisk ? "REPLACE" : "ADD FILE") { showImporter = true }
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.4)
                    .foregroundStyle(Palette.accent)
                    .padding(.vertical, 9)
                    .padding(.horizontal, 10)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(Palette.accent.opacity(0.55), lineWidth: 1))
                    .disabled(vm.importing)
            }
            if vm.importing {
                ProgressView(value: vm.importProgress)
                    .tint(Palette.accent)
            }
        }
        .padding(16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(Palette.hairline, lineWidth: 1))
    }

    private var systemCheck: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SYSTEM CHECK")
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.1)
                .foregroundStyle(Palette.secondaryText)
                .padding(.bottom, 8)
            checkRow("Firmware", detail: vm.hasFirmware ? (vm.bundledFirmware ? "Included with Paralleli" : "Custom firmware") : "Required",
                    state: vm.hasFirmware ? .ready : .needed, symbol: "cpu")
            rule
            checkRow("JIT runtime", detail: vm.jitLive ? "Enabled" : vm.isSimulator ? "Simulator runtime" : "Requested when you start",
                    state: vm.jitLive || vm.isSimulator ? .ready : .waiting, symbol: "bolt")
            rule
            checkRow("Display", detail: vm.plan.map { "\($0.label) · \(settings.resolution.title)" } ?? "Set for this screen",
                    state: .info, symbol: "display")
        }
    }

    private enum CheckState { case ready, needed, waiting, info }

    private func checkRow(_ title: String, detail: String, state: CheckState, symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(state == .ready ? Palette.ready : state == .needed ? Palette.accent : Palette.secondaryText)
                .frame(width: 20)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white)
            Spacer(minLength: 8)
            Text(detail)
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(Palette.secondaryText)
                .multilineTextAlignment(.trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.vertical, 11)
    }

    private var startArea: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch vm.phase {
            case .waitingForJIT:
                HStack(spacing: 12) {
                    ProgressView().tint(Palette.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Waiting for JIT").font(.system(size: 14, weight: .medium))
                        Text("StikDebug should open, attach, and return here.")
                            .font(.footnote).foregroundStyle(Palette.secondaryText)
                    }
                    Spacer(minLength: 4)
                    Button("Cancel") { vm.cancelWaiting() }
                        .buttonStyle(.bordered).tint(Palette.accent)
                }
                .padding(14)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 10))
            case .starting:
                HStack(spacing: 12) {
                    ProgressView().tint(Palette.accent)
                    Text("Starting the machine").font(.system(size: 14, weight: .medium))
                    Spacer()
                }
                .padding(14)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 10))
            case .unpacking:
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Unpacking disk").font(.system(size: 14, weight: .medium))
                        Spacer()
                        Text("\(Int(vm.unpackProgress * 100))%")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Palette.accent)
                    }
                    ProgressView(value: vm.unpackProgress).tint(Palette.accent)
                    Text("This happens once.")
                        .font(.footnote).foregroundStyle(Palette.secondaryText)
                }
                .padding(14)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: 10))
            default:
                Button { vm.start() } label: {
                    HStack {
                        Text("Start Windows")
                            .font(.system(size: 16, weight: .semibold))
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundStyle(Palette.background)
                    .padding(.horizontal, 17)
                    .frame(height: 54)
                    .background(Palette.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(!vm.canStart)
                .opacity(vm.canStart ? 1 : 0.45)
            }

            if let notice = vm.notice {
                Text(notice).font(.footnote).foregroundStyle(Palette.accent)
            } else if !vm.status.isEmpty, vm.phase == .idle {
                Text(vm.status).font(.footnote).foregroundStyle(Palette.secondaryText)
            }
        }
    }

    private var footnote: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !vm.hasDisk {
                Text("Paralleli does not include Windows. Add a Windows 11 ARM64 disk image you created, or copy it to Files › Paralleli › Machines › Win11.")
                    .font(.footnote)
                    .foregroundStyle(Palette.secondaryText)
            }
            Button { showGuide = true } label: {
                HStack(spacing: 6) {
                    Text("DISK IMAGE GUIDE")
                    Image(systemName: "arrow.up.right")
                }
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(Palette.accent)
            }
            .buttonStyle(.plain)
        }
    }

    private var rule: some View {
        Rectangle().fill(Palette.hairline).frame(height: 1)
    }
}

private struct ParallelMark: View {
    var size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .fill(Palette.card)
            Circle()
                .fill(Palette.accent.opacity(0.9))
                .frame(width: size * 0.14, height: size * 0.14)
                .offset(x: size * 0.22, y: -size * 0.2)
            VStack(spacing: size * 0.035) {
                ForEach(0..<3) { index in
                    WaveLine()
                        .stroke(index == 2 ? Palette.ready : Palette.accent,
                                style: StrokeStyle(lineWidth: size * 0.075, lineCap: .round))
                        .frame(height: size * 0.18)
                        .opacity(1 - Double(index) * 0.14)
                }
            }
            .padding(.horizontal, size * 0.18)
            .offset(y: size * 0.08)
        }
        .frame(width: size, height: size)
        .overlay(RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
            .stroke(Palette.hairline, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

private struct WaveLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.midY),
                      control1: CGPoint(x: rect.width * 0.32, y: rect.maxY),
                      control2: CGPoint(x: rect.width * 0.68, y: rect.minY))
        return path
    }
}

/// Short, offline instructions. The long version lives in the repository's README.
struct GuideView: View {
    @Environment(\.dismiss) private var dismiss

    private let steps: [(String, String)] = [
        ("Get Windows 11 for ARM64",
         "Download the ARM64 installer from Microsoft on a Mac or PC. Use your own licence."),
        ("Build the disk image on a computer",
         "The repository's scripts/provision_windows_arm64.py installs Windows into windows11.img. Paralleli provides virtual storage, USB RNDIS networking, audio, and a firmware framebuffer. Network connectivity depends on Windows binding a compatible RNDIS driver and is not guaranteed. scripts/optimize_windows_lite.py is optional."),
        ("Pack it (optional)",
         "build/hvsparse pack windows11.img windows11.hvsparse skips empty space, making the transfer smaller. Paralleli unpacks it on first start."),
        ("Copy it to this device",
         "AirDrop it, or connect a cable and drop it into Files › Paralleli. Then tap Add File, or put it in Machines › Win11 yourself."),
        ("Enable JIT and start",
         "Paralleli needs JIT. Install StikDebug, pair it once, and Paralleli will ask it for JIT when you tap Start."),
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(index + 1). \(step.0)").font(.body.weight(.medium))
                        Text(step.1).font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Disk image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
