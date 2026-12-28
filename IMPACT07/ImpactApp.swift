import SwiftUI
import WebKit
import UIKit
import GameController

@main
struct ImpactApp: App {
    var body: some Scene {
        WindowGroup {
            ImpactRoot()
                .preferredColorScheme(.dark)
                .persistentSystemOverlays(.hidden)
        }
    }
}

final class ImpactSession: ObservableObject {
    @Published var menu = true
    @Published var ready = false
    @Published var playing = false
    @Published var saveable = false
    @Published var map = ""
    @Published var fps = 0
    @Published var connected = false
    @Published var status = ""
    @Published var haptics = UserDefaults.standard.object(forKey: "impact.haptics") as? Bool ?? true {
        didSet { UserDefaults.standard.set(haptics, forKey: "impact.haptics") }
    }

    weak var web: WKWebView?
    private var lastHaptic = Date.distantPast
    private let light = UIImpactFeedbackGenerator(style: .light)

    func invoke(_ method: String, _ arguments: [Any] = []) {
        guard ready, let web,
              let data = try? JSONSerialization.data(withJSONObject: arguments),
              let encoded = String(data: data, encoding: .utf8) else { return }
        // All method names are constants supplied by the app.
        web.evaluateJavaScript("window.impactNative07?.\(method)(...\(encoded))") { [weak self] _, error in
            if let error, method != "controller" {
                self?.status = "Ошибка интерфейса: \(error.localizedDescription)"
            }
        }
    }

    func play() {
        menu = false
        status = ""
        invoke("resume")
    }

    func editHUD() {
        guard ready else { return }
        menu = false
        invoke("editHUD")
    }

    func changeFPS(_ value: Int) {
        fps = value
        invoke("settings", [["cap": value]])
    }

    func scene(_ action: String, slot: Int) {
        status = ""
        invoke("scene", [action, slot])
    }

    func background() {
        guard ready else { return }
        invoke("pause")
        // Read the actual paused state from the bridge rather than treating a menu as active gameplay.
        invoke("open")
        menu = true
    }

    func receive(_ value: [String: Any]) {
        guard let type = value["type"] as? String else { return }
        switch type {
        case "ready", "menu":
            ready = true
            fps = value["cap"] as? Int ?? fps
            map = value["map"] as? String ?? map
            saveable = value["saveable"] as? Bool ?? false
            if type == "ready" { playing = false; invoke("menuVisibility", [menu]) }
            if type == "menu" {
                playing = value["playing"] as? Bool ?? false
                menu = true
            }
        case "status":
            status = value["message"] as? String ?? ""
        case "haptic":
            guard haptics, Date().timeIntervalSince(lastHaptic) > 0.075 else { return }
            lastHaptic = Date()
            light.impactOccurred(intensity: 0.7)
            light.prepare()
        default: break
        }
    }
}

struct ImpactRoot: View {
    @StateObject private var session = ImpactSession()
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            GameView(session: session)
                .ignoresSafeArea()
            if session.menu {
                NativeMenu(session: session)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .background(.black)
        .onChange(of: phase) { _, value in
            if value != .active { session.background() }
        }
    }
}

private struct NativeMenu: View {
    @ObservedObject var session: ImpactSession
    @State private var slot = 1
    @State private var showLoadConfirmation = false
    @State private var showControls = false
    private let orange = Color(red: 1, green: 0.45, blue: 0.23)

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 22) {
                        identity.frame(width: 235, alignment: .leading)
                        Divider().overlay(Color.white.opacity(0.12))
                        controls.frame(minWidth: 340, maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: 18) {
                        identity
                        controls
                    }
                }
                .padding(22)
                .frame(maxWidth: 920, alignment: .leading)
                .frame(minHeight: max(0, geo.size.height - 4))
            }
            .scrollIndicators(.hidden)
        }
        .background {
            ZStack {
                Color.black.opacity(0.86)
                LinearGradient(colors: [Color(red: 0.11, green: 0.16, blue: 0.21), Color.black.opacity(0.85)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(.white)
        .tint(orange)
        .confirmationDialog("Загрузить сохранённую сцену?", isPresented: $showLoadConfirmation, titleVisibility: .visible) {
            Button("Загрузить слот \(slot)", role: .destructive) { session.scene("load", slot: slot) }
            Button("Отмена", role: .cancel) {}
        } message: { Text("Текущая сцена будет заменена содержимым слота.") }
    }

    private var identity: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("IMPACT / 07")
                .font(.system(size: 34, weight: .black, design: .monospaced))
                .italic()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text("iOS  •  0.2")
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .foregroundStyle(orange)
            Rectangle().fill(orange).frame(width: 46, height: 3)
            if !session.ready {
                ProgressView("Загрузка мира…")
                    .font(.caption)
            } else {
                Label(session.playing ? "Игра приостановлена" : "Выбор карты и игра", systemImage: session.playing ? "pause.circle" : "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button {
                session.play()
            } label: {
                Label(session.playing ? "Продолжить" : "Открыть игру", systemImage: "play.fill")
                    .font(.headline.weight(.heavy))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .foregroundStyle(Color.black)
                    .background(orange, in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            Button {
                session.menu = false
                session.invoke("returnToGameMenu")
            } label: {
                Label("Выбор карты", systemImage: "map")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(11)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
            }
            .buttonStyle(.plain)
            .disabled(!session.ready)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Управление и экран").font(.headline)
            HStack {
                Text("Лимит FPS").font(.subheadline)
                Spacer()
                Picker("Лимит FPS", selection: Binding(get: { session.fps }, set: { session.changeFPS($0) })) {
                    Text("Авто").tag(0)
                    ForEach([30, 45, 60, 90, 120], id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.menu)
                .disabled(!session.ready)
            }
            Toggle("Тактильная отдача", isOn: $session.haptics)
                .font(.subheadline)
            Button {
                session.editHUD()
            } label: {
                HStack { Label("Редактор HUD", systemImage: "square.dashed"); Spacer(); Image(systemName: "chevron.right") }
                    .font(.subheadline.weight(.semibold))
                    .padding(10)
                    .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(!session.ready)
            DisclosureGroup(isExpanded: $showControls) {
                Text("Левый стик — движение, правый — обзор. A / ✕ — прыжок; X / □ — действие; Y / △ — перезарядка; B / ○ — приседание; LB/RB — выбор предмета; LT/RT — прицел и действие; Menu/Options — пауза. На специальных картах назначение кнопок может отличаться.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 5)
            } label: {
                Label(session.connected ? "Геймпад подключён" : "Подключить геймпад в настройках Bluetooth", systemImage: "gamecontroller")
                    .font(.subheadline)
            }
            Divider()
            Text("Сохранение сцены").font(.headline)
            HStack {
                Picker("Слот", selection: $slot) {
                    ForEach(1...3, id: \.self) { Text("Слот \($0)").tag($0) }
                }.pickerStyle(.segmented)
                Button("Сохранить") { session.scene("save", slot: slot) }.buttonStyle(.borderedProminent)
                Button("Загрузить") { showLoadConfirmation = true }.buttonStyle(.bordered)
            }
            .font(.caption.weight(.semibold))
            .disabled(!session.ready || !session.saveable)
            if !session.saveable && session.ready { Text("Эта карта не поддерживает сохранение сцены.").font(.caption).foregroundStyle(.secondary) }
            if !session.status.isEmpty { Text(session.status).font(.caption).foregroundStyle(orange) }
        }
    }
}

struct GameView: UIViewRepresentable {
    @ObservedObject var session: ImpactSession

    // A weak message forwarding proxy avoids a WKUserContentController retain cycle.
    class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        weak var session: ImpactSession?
        weak var web: WKWebView?
        private var timer: Timer?
        private var controllerWasConnected = false
        private var controllerSent: [Float] = []
        private var lastControllerSend = Date.distantPast

        init(session: ImpactSession) { self.session = session }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let body = message.body as? [String: Any] { session?.receive(body) }
        }
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            session?.ready = false
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            session?.status = error.localizedDescription
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            session?.status = error.localizedDescription
        }

        func startControllerPolling() {
            timer?.invalidate()
            timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                self?.pollController()
            }
        }
        func stopControllerPolling() { timer?.invalidate(); timer = nil }

        private func pollController() {
            guard let session else { return }
            let pad = GCController.controllers().compactMap(\.extendedGamepad).first
            if session.connected != (pad != nil) { session.connected = pad != nil }
            guard let p = pad else {
                if controllerWasConnected { session.invoke("controller", [NSNull()]) }
                controllerWasConnected = false
                controllerSent = []
                return
            }
            controllerWasConnected = true
            guard session.ready, !session.menu, UIApplication.shared.applicationState == .active else { return }
            let axes: [Float] = [p.leftThumbstick.xAxis.value, -p.leftThumbstick.yAxis.value,
                                 p.rightThumbstick.xAxis.value, -p.rightThumbstick.yAxis.value]
            let buttons: [Float] = [
                p.buttonA.value, p.buttonB.value, p.buttonX.value, p.buttonY.value,
                p.leftShoulder.value, p.rightShoulder.value, p.leftTrigger.value, p.rightTrigger.value,
                p.buttonOptions?.value ?? 0, p.buttonMenu.value,
                p.leftThumbstickButton?.value ?? 0, p.rightThumbstickButton?.value ?? 0,
                p.dpad.up.value, p.dpad.down.value, p.dpad.left.value, p.dpad.right.value
            ]
            let values = axes + buttons
            let changed = values.count != controllerSent.count || zip(values, controllerSent).contains { abs($0.0 - $0.1) > 0.01 }
            guard changed || Date().timeIntervalSince(lastControllerSend) >= 0.2 else { return }
            controllerSent = values
            lastControllerSend = Date()
            session.invoke("controller", [["axes": axes, "buttons": buttons]])
        }
        deinit { timer?.invalidate() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(session: session) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.websiteDataStore = .default()
        config.userContentController.add(context.coordinator, name: "impact")
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.allowsBackForwardNavigationGestures = false
        web.isInspectable = true
        context.coordinator.web = web
        session.web = web
        context.coordinator.startControllerPolling()
        if let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Web") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            web.loadHTMLString("<body style='background:black;color:white'>Game resources missing</body>", baseURL: nil)
        }
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.stopControllerPolling()
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: "impact")
        uiView.navigationDelegate = nil
    }
}
