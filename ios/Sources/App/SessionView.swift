// SPDX-License-Identifier: GPL-2.0-or-later
import SafariServices
import SwiftUI
import UIKit

/// Windows on screen.
///
/// Landscape: the picture fills the screen (or the part of it clear of the camera and rounded
/// corners), and the controls sit in the margin beside it, so nothing covers Windows.
/// Portrait: the picture is on top, with the controls, a trackpad and the keyboard below it.
struct SessionView: View {
    @ObservedObject var vm: VMController
    @ObservedObject var settings: AppSettings

    @State private var keyboardShown = false
    @State private var showsTop = false
    @State private var keyboardHeight: CGFloat = 0
    @State private var cameraOnLeft = true
    @State private var showSettings = false
    @State private var confirmShutDown = false
    @State private var confirmStop = false
    @State private var toast: String?
    @State private var hideSizeHint = false

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            let full = CGSize(width: geo.size.width + insets.leading + insets.trailing,
                              height: geo.size.height + insets.top + insets.bottom)
            ZStack(alignment: .topLeading) {
                Color.black
                if full.width > full.height {
                    landscape(full: full, insets: insets)
                } else {
                    portrait(full: full, insets: insets)
                }
                KeyboardHost(isShown: $keyboardShown, showsTop: $showsTop, canFlip: full.width > full.height)
                    .frame(width: 1, height: 1)
                overlays(full: full, top: full.width > full.height ? 10 : insets.top + 8)
            }
            .frame(width: full.width, height: full.height, alignment: .topLeading)
            .ignoresSafeArea()
            .onChange(of: settings.fit) { _, _ in
                if let plan = vm.plan, vm.guestSize.width > 0,
                   abs(plan.aspect - vm.guestSize.width / vm.guestSize.height) > 0.02 {
                    show("Applies the next time Windows starts")
                }
            }
        }
        .ignoresSafeArea(.keyboard)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .all)
        .statusBarHidden(true)
        .onAppear {
            vm.applyDisplayOptions()
            readOrientation()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { readOrientation() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let height = max(0, UIScreen.main.bounds.height - end.minY)
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = height }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) { keyboardHeight = 0 }
        }
        .onChange(of: settings.limitTo30) { _, _ in vm.applyDisplayOptions() }
        .onChange(of: settings.sharpPixels) { _, _ in vm.applyDisplayOptions() }
        .sheet(isPresented: $showSettings) { SettingsView(vm: vm, settings: settings) }
        .sheet(item: $vm.guestLink) { link in SafariSheet(url: link.url).ignoresSafeArea() }
        .confirmationDialog("Shut down Windows?", isPresented: $confirmShutDown, titleVisibility: .visible) {
            Button("Shut Down") { vm.shutDown() }
        } message: {
            Text("This presses the power button. Windows closes your apps and turns off.")
        }
        .confirmationDialog("Force Windows to stop?", isPresented: $confirmStop, titleVisibility: .visible) {
            Button("Force Stop", role: .destructive) { vm.forceStop() }
        } message: {
            Text("Like pulling the plug: unsaved work in Windows is lost.")
        }
    }

    // MARK: Layout

    private var aspect: CGFloat {
        if vm.guestSize.width > 0, vm.guestSize.height > 0 { return vm.guestSize.width / vm.guestSize.height }
        return vm.plan?.aspect ?? 16.0 / 9.0
    }

    private func fitted(in area: CGRect) -> CGRect {
        var size = CGSize(width: area.width, height: area.width / aspect)
        if size.height > area.height {
            size = CGSize(width: area.height * aspect, height: area.height)
        }
        return CGRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height)
    }

    @ViewBuilder
    private func landscape(full: CGSize, insets: EdgeInsets) -> some View {
        let hasControlRail = DisplayPlan.usesControlRail(bounds: full)
        let railWidth = hasControlRail ? DisplayPlan.controlRailWidth : 0
        let side = max(insets.leading, insets.trailing)
        let keepClear = settings.fit == .safe && side >= 44
        let contentWidth = full.width - railWidth
        let area = keepClear
            ? CGRect(x: side, y: 0, width: contentWidth - 2 * side, height: full.height)
            : CGRect(x: 0, y: 0, width: contentWidth, height: full.height)
        // Never stretched: Windows is started with a display of exactly this area's shape, so the
        // picture fits it. (If the setting changed since Windows started, it fits as well as its
        // shape allows until the next start.)
        let frame = fitted(in: area)
        let visibleHeight = full.height - keyboardHeight
        let lift = (keyboardHeight > 0 && !showsTop) ? max(0, frame.maxY - visibleHeight) : 0
        // Controls go in the margin away from the camera; without a margin they float over the edge.
        let margin = max(frame.minX, 0)
        let columnWidth: CGFloat = 44
        let floating = margin < columnWidth && !hasControlRail
        let columnX: CGFloat
        if margin >= columnWidth {
            columnX = cameraOnLeft ? full.width - margin / 2 : margin / 2
        } else {
            columnX = cameraOnLeft ? full.width - columnWidth / 2 - 10 : columnWidth / 2 + 10
        }

        screen
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY - lift)

        if hasControlRail {
            Rectangle()
                .fill(Palette.card.opacity(0.7))
                .overlay(alignment: .leading) { Rectangle().fill(Palette.hairline).frame(width: 1) }
                .frame(width: railWidth, height: full.height)
                .offset(x: full.width - railWidth)
        }

        // With the keyboard up there is no room for the column; the key bar has what is needed.
        if keyboardHeight == 0, vm.phase == .running {
            if hasControlRail {
                controls(vertical: true)
                    .frame(width: columnWidth, height: full.height)
                    .frame(width: railWidth, height: full.height)
                    .offset(x: full.width - railWidth)
                    .transition(.opacity)
            } else if floating, settings.controlsFolded {
                // Over the picture the column hides part of Windows, so it folds down to a tab.
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { settings.controlsFolded = false }
                } label: {
                    Image(systemName: cameraOnLeft ? "chevron.compact.left" : "chevron.compact.right")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 56)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .glass(in: Capsule(), interactive: true)
                .opacity(0.75)
                .accessibilityLabel("Show controls")
                .frame(width: 22, height: full.height)
                .offset(x: cameraOnLeft ? full.width - 22 - 6 : 6, y: 0)
                .transition(.opacity)
            } else {
                VStack(spacing: 12) {
                    controls(vertical: true)
                    if floating {
                        GlassButton(symbol: cameraOnLeft ? "chevron.right" : "chevron.left", label: "Hide controls") {
                            withAnimation(.easeOut(duration: 0.2)) { settings.controlsFolded = true }
                        }
                    }
                }
                .frame(width: columnWidth, height: full.height)
                .offset(x: columnX - columnWidth / 2, y: 0)
                .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private func portrait(full: CGSize, insets: EdgeInsets) -> some View {
        let top = insets.top
        let frame = CGRect(x: 0, y: top, width: full.width, height: full.width / aspect)
        let barHeight: CGFloat = 60
        let bottom = keyboardHeight > 0 ? full.height - keyboardHeight : full.height - max(insets.bottom, 12)
        let padTop = frame.maxY + barHeight
        let padHeight = max(0, bottom - padTop - 8)

        screen
            .frame(width: frame.width, height: frame.height)
            .offset(x: 0, y: frame.minY)

        if vm.phase == .running {
            controls(vertical: false)
                .frame(width: full.width, height: barHeight)
                .offset(x: 0, y: frame.maxY)
        }

        if padHeight > 60 {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(Palette.card)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Palette.hairline, lineWidth: 1)
                Text("Trackpad")
                    .font(.footnote)
                    .foregroundStyle(Color.white.opacity(0.18))
                TrackpadPad(settings: settings, guestSize: vm.guestSize) { keyboardShown.toggle() }
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .frame(width: full.width - 24, height: padHeight)
            .offset(x: 12, y: padTop)
        }
    }

    private var screen: some View {
        GuestScreen(settings: settings, guestSize: vm.guestSize, desktopRect: vm.desktopRect) {
            keyboardShown.toggle()
        }
    }

    // MARK: Controls

    @ViewBuilder
    private func controls(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            menu
            GlassButton(symbol: "keyboard", label: "Keyboard", active: keyboardShown) {
                keyboardShown.toggle()
            }
            GlassButton(symbol: settings.touchMode.symbol,
                        label: settings.touchMode == .direct ? "Switch to trackpad" : "Switch to touch") {
                settings.touchMode = settings.touchMode == .direct ? .trackpad : .direct
                show(settings.touchMode == .direct ? "Touch" : "Trackpad")
            }
            GlassButton(symbol: "square.grid.2x2", label: "Windows key") {
                GuestKeyboard.shared.tapModifier(HID.win)
            }
            if settings.showStats || vm.thermalLimited {
                VStack(spacing: 1) {
                    if vm.thermalLimited {
                        Image(systemName: "thermometer.medium")
                            .font(.system(size: 12))
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Slowed to cool down")
                    }
                    if settings.showStats {
                        Text("\(vm.fps)")
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                        Text("fps")
                            .font(.system(size: 9))
                            .foregroundStyle(Palette.secondaryText)
                    }
                }
                .foregroundStyle(.white.opacity(0.8))
                .frame(minWidth: 40)
            }
        }
    }

    private var menu: some View {
        Menu {
            Menu {
                Button("Ctrl + Alt + Del") { WinIOSBridge.shared.sendCtrlAltDel() }
                Button("Task Manager") { GuestKeyboard.shared.tap(HID.escape, modifiers: [HID.ctrl, HID.shift]) }
                Button("Switch App") { GuestKeyboard.shared.tap(HID.tab, modifiers: [HID.alt]) }
                Button("Close Window") { GuestKeyboard.shared.tap(HID.f1 + 3, modifiers: [HID.alt]) }
                Button("Show Desktop") { GuestKeyboard.shared.tap(0x07, modifiers: [HID.win]) }
                Button("Escape") { GuestKeyboard.shared.tap(HID.escape) }
                Button("Print Screen") { GuestKeyboard.shared.tap(HID.printScreen) }
            } label: {
                Label("Send Keys", systemImage: "command")
            }
            Section {
                Button {
                    if let text = UIPasteboard.general.string, !text.isEmpty {
                        GuestKeyboard.shared.type(text)
                    } else {
                        show("Clipboard has no text")
                    }
                } label: { Label("Type Clipboard", systemImage: "doc.on.clipboard") }
                Button {
                    show(vm.saveScreenshot() ? "Saved to Files › Paralleli › Screenshots" : "Could not save")
                } label: { Label("Save Screenshot", systemImage: "camera") }
                Button { showSettings = true } label: { Label("Settings", systemImage: "gearshape") }
            }
            Section {
                Button { confirmShutDown = true } label: { Label("Shut Down…", systemImage: "power") }
                Button(role: .destructive) { confirmStop = true } label: { Label("Force Stop…", systemImage: "xmark.octagon") }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .contentShape(Circle())
        }
        .glass(in: Circle(), interactive: true)
        .accessibilityLabel("Menu")
    }

    // MARK: Overlays

    @ViewBuilder
    private func overlays(full: CGSize, top: CGFloat) -> some View {
        if vm.phase == .running, vm.guestSize.width == 0 {
            VStack(spacing: 12) {
                ProgressView()
                Text("Starting").font(.footnote).foregroundStyle(Palette.secondaryText)
            }
            .frame(width: full.width, height: full.height)
            .allowsHitTesting(false)
        }

        if case .stopped(let reason) = vm.phase {
            VStack(spacing: 14) {
                Text("Windows has stopped").font(.headline)
                // "halt" is the ordinary end: Windows shut down, or was stopped from the menu.
                Text((reason.contains("halt") ? "" : reason + "\n") + "To start it again, close Paralleli and open it.")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.secondaryText)
                Button("Close Paralleli") {
                    UIControl().sendAction(#selector(URLSessionTask.suspend), to: UIApplication.shared, for: nil)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { exit(0) }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .foregroundStyle(.black)
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Palette.hairline, lineWidth: 1))
            .frame(width: full.width, height: full.height)
        }

        if vm.phase == .running, vm.desktopIsScaled, !hideSizeHint, keyboardHeight == 0 {
            // At the top: the bottom edge is where the Windows taskbar is.
            sizeHint
                .padding(.horizontal, 12)
                .frame(width: full.width)
                .offset(y: top)
                .transition(.opacity)
        }

        if let toast {
            Text(toast)
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .glass(in: Capsule())
                .frame(width: full.width)
                .offset(y: top + 6)
                .transition(.opacity)
                .allowsHitTesting(false)
        }
    }

    /// Windows remembers the desktop size it last used and scales it into the picture. Only
    /// Windows can change that, so say where.
    private var sizeHint: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Windows is set to a smaller desktop")
                    .font(.footnote.weight(.semibold))
                Text("Windows is using its built-in display driver and kept a previous desktop size. Change it in Settings › System › Display › Display resolution › \(vm.guestSize.width > 0 ? "\(Int(vm.guestSize.width)) × \(Int(vm.guestSize.height))" : "the recommended size"). Touch stays lined up meanwhile.")
                    .font(.caption)
                    .foregroundStyle(Palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                withAnimation(.easeOut(duration: 0.2)) { hideSizeHint = true }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.8))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .frame(maxWidth: 440)
        .glass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func show(_ text: String) {
        withAnimation(.easeOut(duration: 0.2)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            if toast == text { withAnimation(.easeIn(duration: 0.25)) { toast = nil } }
        }
    }

    private func readOrientation() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        // landscapeRight: the top of the device, and with it the camera, is on the left.
        cameraOnLeft = scene?.interfaceOrientation != .landscapeLeft
    }
}

struct SafariSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
