// Günlük araçlar: zamanlayıcı, hızlı not, ekran görüntüsü. İnternete çıkmaz.

import AppKit
import SwiftUI

// MARK: - Zamanlayıcı

@MainActor
final class Zamanlayici: ObservableObject {
    enum Durum: Equatable { case bos, calisiyor(Date), durdu(TimeInterval), bitti }
    @Published private(set) var durum = Durum.bos { didSet { degisti() } }
    var degisti: () -> Void = {}
    private var saat: Timer?
    private var etkinlik: NSObjectProtocol?
    private var caldi = 0

    /// Panel kapalıyken çentiğin yanında gösterilir.
    var kulakta: Bool { durum != .bos }

    func baslat(_ sure: TimeInterval) {
        temizle()
        let bitis = Date().addingTimeInterval(sure)
        // Mac'in uygulamayı yavaşlatmasını ve süre dolmadan uyumasını engeller.
        etkinlik = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Zamanlayıcı çalışıyor")
        let t = Timer(fire: bitis, interval: 0, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.doldu() } }
        RunLoop.main.add(t, forMode: .common)
        saat = t
        durum = .calisiyor(bitis)
    }
    func duraklat() {
        guard case .calisiyor(let b) = durum else { return }
        temizle()
        durum = .durdu(max(1, b.timeIntervalSinceNow))
    }
    func surdur() { if case .durdu(let k) = durum { baslat(k) } }
    func iptal() { temizle(); if durum != .bos { durum = .bos } }
    /// Panel açılınca "bitti" uyarısı ve ses susar.
    func goruldu() { if durum == .bitti { iptal() } }

    private func doldu() {
        temizle()
        durum = .bitti
        caldi = 0
        cal()
        let t = Timer(timeInterval: 1.6, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.cal() } }
        RunLoop.main.add(t, forMode: .common)
        saat = t
    }
    private func cal() {
        caldi += 1
        if caldi > 6 { saat?.invalidate(); saat = nil; return }
        NSSound(named: "Glass")?.play()
    }
    private func temizle() {
        saat?.invalidate(); saat = nil
        if let e = etkinlik { ProcessInfo.processInfo.endActivity(e); etkinlik = nil }
    }

    static func metin(_ s: TimeInterval) -> String {
        let n = max(0, Int(s.rounded(.up)))
        return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60)
    }
}

/// Kalan süreyi saniyede bir yeniler.
struct KalanSure: View {
    @ObservedObject var zaman: Zamanlayici
    var body: some View {
        switch zaman.durum {
        case .calisiyor(let b):
            TimelineView(.periodic(from: b.addingTimeInterval(-86_400), by: 1)) { _ in Text(Zamanlayici.metin(b.timeIntervalSinceNow)).monospacedDigit() }
        case .durdu(let k): Text(Zamanlayici.metin(k)).monospacedDigit().foregroundStyle(.secondary)
        case .bitti: Text("Bitti").foregroundStyle(.orange)
        case .bos: EmptyView()
        }
    }
}

struct ZamanlayiciGorunumu: View {
    @ObservedObject var zaman: Zamanlayici
    @State private var dakika = 10
    var body: some View {
        VStack(spacing: 10) {
            switch zaman.durum {
            case .bos, .bitti:
                Text("Zamanlayıcı").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    ForEach([5, 15, 25], id: \.self) { d in
                        Button("\(d) dk") { zaman.baslat(Double(d) * 60) }
                    }
                }
                HStack(spacing: 6) {
                    TextField("Dakika", value: $dakika, format: .number.grouping(.never)).textFieldStyle(.roundedBorder).frame(width: 44)
                        .onSubmit(baslat)
                    Text("dakika").font(.system(size: 11)).foregroundStyle(.secondary)
                    Button("Başlat", action: baslat)
                }
            default:
                KalanSure(zaman: zaman).font(.system(size: 32, weight: .semibold))
                HStack(spacing: 8) {
                    if case .durdu = zaman.durum { Button("Sürdür") { zaman.surdur() } } else { Button("Duraklat") { zaman.duraklat() } }
                    Button("İptal") { zaman.iptal() }
                }
            }
        }
        .controlSize(.small)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func baslat() {
        dakika = min(max(dakika, 1), 720)
        zaman.baslat(Double(dakika) * 60)
    }
}

// MARK: - Hızlı not (yalnızca bu Mac'in diskinde, tek dosya)

@MainActor
final class HizliNot: ObservableObject {
    @Published var metin = "" { didSet { if metin != oldValue { zamanla() } } }
    @Published private(set) var hata: String?
    private let dosya: URL
    private var bekleyen: Task<Void, Never>?
    private var kayitli = ""

    init(dosya: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MacOS Çentik/not.txt")) {
        self.dosya = dosya
        guard FileManager.default.fileExists(atPath: dosya.path) else { return }
        do { kayitli = try String(contentsOf: dosya, encoding: .utf8); metin = kayitli }
        catch { hata = "Not okunamadı" }   // okunamayan notun üzerine yazılmaz
    }
    private func zamanla() {
        bekleyen?.cancel()
        bekleyen = Task { try? await Task.sleep(for: .milliseconds(500)); if !Task.isCancelled { kaydet() } }
    }
    /// Panel kapanırken ve çıkışta da çağrılır.
    func kaydet() {
        bekleyen?.cancel()
        guard metin != kayitli, hata != "Not okunamadı" else { return }
        do {
            try FileManager.default.createDirectory(at: dosya.deletingLastPathComponent(), withIntermediateDirectories: true)
            try metin.write(to: dosya, atomically: true, encoding: .utf8)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: dosya.path)
            kayitli = metin
            hata = nil
        } catch { hata = "Not kaydedilemedi" }
    }
}

struct NotGorunumu: View {
    @ObservedObject var not: HizliNot
    var body: some View {
        TextEditor(text: $not.metin)
            .font(.system(size: 12)).scrollContentBackground(.hidden).padding(.horizontal, -5)
            .overlay(alignment: .topLeading) {
                if not.metin.isEmpty { Text("Not yaz…").font(.system(size: 12)).foregroundStyle(.secondary).allowsHitTesting(false) }
            }
            .overlay(alignment: .bottomTrailing) {
                if let h = not.hata { Text(h).font(.system(size: 10)).foregroundStyle(.orange) }
            }
            .accessibilityLabel("Hızlı not")
    }
}

// MARK: - Ekran görüntüsü

enum EkranGoruntusu {
    private static let anahtar = "ekranKlasoru"
    /// Kullanıcının seçtiği klasör; hiç seçilmediyse ya da artık yoksa (silinmiş, disk takılı değil) nil.
    static var klasor: URL? {
        guard let y = UserDefaults.standard.string(forKey: anahtar) else { return nil }
        var klasorMu: ObjCBool = false
        return FileManager.default.fileExists(atPath: y, isDirectory: &klasorMu) && klasorMu.boolValue ? URL(fileURLWithPath: y) : nil
    }
    /// Kayıt yerini sorar; vazgeçilirse nil döner ve eski seçim değişmez.
    @MainActor static func klasorSec() async -> URL? {
        let p = NSOpenPanel()
        p.canChooseDirectories = true; p.canChooseFiles = false; p.canCreateDirectories = true
        p.message = "Ekran görüntüleri nereye kaydedilsin?"
        p.prompt = "Buraya kaydet"
        p.directoryURL = klasor ?? FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
        NSApp.activate(ignoringOtherApps: true)
        guard await p.begin() == .OK, let u = p.url else { return nil }
        UserDefaults.standard.set(u.path, forKey: anahtar)
        return u
    }

    /// Mac'in kendi bölge seçme aracını açar; Esc ile vazgeçilirse nil döner.
    static func al(_ klasor: URL) async -> URL? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        let hedef = klasor.appendingPathComponent("Ekran \(f.string(from: Date())).png")
        return await Task.detached {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            p.arguments = ["-i", hedef.path]
            guard (try? p.run()) != nil else { return nil }
            p.waitUntilExit()
            return FileManager.default.fileExists(atPath: hedef.path) ? hedef : nil
        }.value
    }
}
