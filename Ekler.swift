// Seçilebilir özellikler, ayar sayfası ve ek araçlar (kamera aynası, tarih hesaplayıcı, uyanık tut).

@preconcurrency import AVFoundation
import IOKit.pwr_mgt
import ServiceManagement
import SwiftUI

// MARK: - Özellik seçimi

enum Ozellik: String, CaseIterable, Identifiable {
    case muzik, denetim, sistem, kullanim, pano, raf, pdf, ekran, zaman, not, tarih, ayna, disk, indirilen, cikis, mikrofon, gorunum, uyanik, wifi
    var id: String { rawValue }
    /// Panelde kutu olarak görünenler, sırasıyla.
    static let kutular: [Ozellik] = [.muzik, .denetim, .sistem, .kullanim, .zaman, .not, .tarih, .ayna, .disk, .indirilen]

    var ad: String {
        switch self {
        case .muzik: "Müzik"
        case .denetim: "Ses ve parlaklık"
        case .sistem: "CPU, GPU, RAM"
        case .kullanim: "Gemini kullanımı"
        case .pano: "Kopyalama geçmişi"
        case .raf: "Dosya rafı"
        case .pdf: "PDF araçları"
        case .ekran: "Ekran görüntüsü"
        case .zaman: "Zamanlayıcı"
        case .not: "Hızlı not"
        case .tarih: "Tarih hesaplayıcı"
        case .ayna: "Kamera aynası"
        case .disk: "Disk çıkarma"
        case .indirilen: "Son indirilenler"
        case .cikis: "Ses çıkışı seçimi"
        case .mikrofon: "Mikrofon düğmesi"
        case .gorunum: "Koyu görünüm düğmesi"
        case .uyanik: "Uyanık tut düğmesi"
        case .wifi: "Wi-Fi durumu"
        }
    }
    var aciklama: String {
        switch self {
        case .muzik: "Apple Music'te çalan şarkı"
        case .denetim: "Ses, ekran ve klavye ışığı"
        case .sistem: "Mac'in ne kadar meşgul olduğu"
        case .kullanim: "agy programıyla, internete bağlanır"
        case .pano: "Son 20 metin, yalnızca bellekte"
        case .raf: "Dosya bekletme ve AirDrop"
        case .pdf: "Raftaki dosyaları çevir, birleştir"
        case .ekran: "Seçtiğin bölge rafa düşer"
        case .zaman: "Geri sayım, bitince ses çalar"
        case .not: "Yalnızca bu Mac'te durur"
        case .tarih: "Tarihe gün, hafta, ay ekle"
        case .ayna: "Görüntü kaydedilmez"
        case .disk: "Harici diskin boş alanı, güvenle çıkar"
        case .indirilen: "İndirilenler'deki son dört dosya"
        case .cikis: "Ses kaydırıcısının yanında"
        case .mikrofon: "Tek tıkla mikrofonu kapatır"
        case .gorunum: "Koyu ve açık arasında geçer"
        case .uyanik: "Mac'in uyumasını engeller"
        case .wifi: "Üst şeritte bağlantı simgesi"
        }
    }
    var varsayilan: Bool {
        switch self {
        case .kullanim, .denetim, .pdf, .ekran, .zaman, .not, .tarih, .ayna, .disk, .indirilen, .cikis, .mikrofon, .gorunum, .uyanik: false
        case .pano: UserDefaults.standard.object(forKey: "panoAcik") as? Bool ?? true
        default: true
        }
    }
}

@MainActor
final class Ozellikler: ObservableObject {
    @Published private(set) var secili: Set<Ozellik>
    var degisti: () -> Void = {}

    init() {
        secili = Set(Ozellik.allCases.filter { UserDefaults.standard.object(forKey: "ozellik.\($0.rawValue)") as? Bool ?? $0.varsayilan })
    }
    func acik(_ o: Ozellik) -> Bool { secili.contains(o) }
    func ayarla(_ o: Ozellik, _ ac: Bool) {
        var y = secili
        if ac { y.insert(o) } else { y.remove(o) }
        // PDF araçları rafın içinde durur, ekran görüntüsü rafa düşer.
        if o == .pdf || o == .ekran, ac { y.insert(.raf) }
        if o == .raf, !ac { y.remove(.pdf); y.remove(.ekran) }
        // Ses çıkışı düğmesi ses kaydırıcısının yanındadır.
        if o == .cikis, ac { y.insert(.denetim) }
        if o == .denetim, !ac { y.remove(.cikis) }
        secili = y
        for x in Ozellik.allCases { UserDefaults.standard.set(y.contains(x), forKey: "ozellik.\(x.rawValue)") }
        degisti()
    }

    /// Açık kutular satırlara bölünür; tek başına kutu kalmasın diye 4 → 2+2, 7 → 3+2+2.
    var satirlar: [[Ozellik]] {
        var k = Ozellik.kutular.filter(acik), s: [[Ozellik]] = []
        while !k.isEmpty {
            let n = k.count == 4 ? 2 : min(3, k.count)
            s.append(Array(k.prefix(n))); k.removeFirst(n)
        }
        return s
    }
    /// Panelin açık boyu; görünümdeki yüksekliklerle aynı tutulur.
    func boyut(ust: CGFloat, ayar: Bool) -> CGSize {
        if ayar { return CGSize(width: 700, height: ust + 70 + CGFloat((Ozellik.allCases.count + 1) / 2) * 46) }
        var h = ust + 14 + CGFloat(satirlar.count) * 152
        if acik(.pano) { h += 86 }
        if acik(.raf) { h += 92 }
        if satirlar.isEmpty, !acik(.pano), !acik(.raf) { h += 70 }
        return CGSize(width: 700, height: h)
    }
}

/// Mac'in hazır anahtarı, Çentik öndeki uygulama değilken griye döner; bu her zaman renkli kalır.
struct RenkliAnahtar: ToggleStyle {
    func makeBody(configuration c: Configuration) -> some View {
        Button { c.isOn.toggle() } label: {
            HStack(spacing: 7) {
                Capsule().fill(c.isOn ? Color(red: 0.2, green: 0.78, blue: 0.35) : .white.opacity(0.16)).frame(width: 32, height: 18)
                    .overlay(alignment: c.isOn ? .trailing : .leading) { Circle().fill(.white.opacity(c.isOn ? 1 : 0.55)).padding(2) }
                c.label
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.15), value: c.isOn)
        .accessibilityRepresentation { Toggle(isOn: c.$isOn) { c.label } }
    }
}

struct AyarSayfasi: View {
    @ObservedObject var ozellikler: Ozellikler
    let klasorDegistir: () -> Void
    @State private var giriste = SMAppService.mainApp.status == .enabled
    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 6) {
                ForEach(Ozellik.allCases) { o in
                    let acik = ozellikler.acik(o)
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(o.ad).font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(acik ? 1 : 0.6))
                            Text(o.aciklama).font(.system(size: 10)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle(isOn: Binding(get: { acik }, set: { ozellikler.ayarla(o, $0) })) { EmptyView() }
                            .toggleStyle(RenkliAnahtar()).accessibilityLabel(o.ad)
                    }
                    .padding(.horizontal, 11).frame(height: 40)
                    .background(.white.opacity(acik ? 0.11 : 0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
            HStack {
                Toggle("Mac açılınca başlat", isOn: Binding(get: { giriste }, set: { ac in
                    try? ac ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    giriste = SMAppService.mainApp.status == .enabled
                })).toggleStyle(RenkliAnahtar()).font(.system(size: 12))
                Spacer()
                if ozellikler.acik(.ekran) {
                    Button("Görüntü klasörü: \(EkranGoruntusu.klasor?.lastPathComponent ?? "seçilmedi")", action: klasorDegistir)
                        .controlSize(.small).lineLimit(1).truncationMode(.middle).frame(maxWidth: 320, alignment: .trailing)
                        .help(EkranGoruntusu.klasor?.path ?? "Ekran görüntülerinin kaydedileceği klasörü seç")
                }
                Button("Çentik'ten çık") { NSApp.terminate(nil) }.controlSize(.small)
            }
            .padding(.horizontal, 4)
        }
    }
}

// MARK: - Uyanık tut

@MainActor
final class Uyanik: ObservableObject {
    @Published private(set) var acik = false
    private var kimlik: IOPMAssertionID = 0
    /// Ekran kararabilir ama Mac uyumaz. Kapak kapatılırsa ya da Çentik kapanırsa etkisi biter.
    func degistir() { acik ? birak() : tut() }
    private func tut() {
        acik = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                           "Çentik: uyanık tut" as CFString, &kimlik) == kIOReturnSuccess
    }
    func birak() {
        guard acik else { return }
        IOPMAssertionRelease(kimlik)
        acik = false
    }
}

struct UyanikDugmesi: View {
    @ObservedObject var uyanik: Uyanik
    var body: some View {
        Button { uyanik.degistir() } label: {
            Image(systemName: uyanik.acik ? "cup.and.saucer.fill" : "cup.and.saucer").foregroundStyle(uyanik.acik ? .orange : .primary)
        }
        .font(.system(size: 12, weight: .medium)).buttonStyle(.plain)
        .help(uyanik.acik ? "Mac uyanık tutuluyor, kapatmak için tıkla" : "Mac'i uyanık tut")
        .accessibilityLabel(uyanik.acik ? "Uyanık tutmayı kapat" : "Mac'i uyanık tut")
    }
}

// MARK: - Tarih hesaplayıcı

enum TarihHesabi {
    enum Birim: String, CaseIterable, Identifiable { case gun = "gün", hafta = "hafta", ay = "ay"; var id: String { rawValue } }
    /// Başlangıç günü sayılmaz: 1 Ocak + 7 gün = 8 Ocak. Ayda karşılığı olmayan gün ayın son gününe iner.
    static func hesapla(_ t: Date, _ n: Int, _ b: Birim) -> Date {
        var c = Calendar(identifier: .gregorian); c.timeZone = .current
        let p: Calendar.Component = b == .ay ? .month : .day
        return c.date(byAdding: p, value: b == .hafta ? n * 7 : n, to: c.startOfDay(for: t)) ?? t
    }
}

struct TarihGorunumu: View {
    @State private var baslangic = Date()
    @State private var miktar = 2
    @State private var birim = TarihHesabi.Birim.hafta
    var body: some View {
        let son = TarihHesabi.hesapla(baslangic, miktar, birim)
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                DatePicker("Başlangıç", selection: $baslangic, displayedComponents: .date).datePickerStyle(.stepperField).labelsHidden()
                Spacer(minLength: 4)
                Button("Bugün") { baslangic = Date() }
            }
            HStack(spacing: 4) {
                TextField("Miktar", value: $miktar, format: .number.grouping(.never)).textFieldStyle(.roundedBorder).frame(width: 40)
                Picker("Birim", selection: $birim) { ForEach(TarihHesabi.Birim.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden()
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(son, format: .dateTime.day().month(.wide).year().weekday(.wide)).font(.system(size: 13, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.75)
                if Calendar.current.isDateInWeekend(son) {
                    Text("Hafta sonuna denk geliyor").foregroundStyle(.orange)
                }
                Text("Resmî ve adli tatil hesaba katılmaz").foregroundStyle(.secondary)
            }
            .font(.system(size: 9.5))
        }
        .controlSize(.small)
        .environment(\.locale, Locale(identifier: "tr_TR"))
        .onChange(of: miktar) { _, y in miktar = min(max(y, -9999), 9999) }
    }
}

// MARK: - Kamera aynası (yalnızca önizleme; kayıt ya da kare alma çıkışı yoktur)

@MainActor
final class Ayna: ObservableObject {
    enum Durum { case kapali, acik, izinYok, kameraYok }
    @Published private(set) var durum = Durum.kapali
    let oturum = AVCaptureSession()
    private let kuyruk = DispatchQueue(label: "centik.kamera")
    private var istendi = false

    func ac() {
        istendi = true
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: baslat()
        case .notDetermined:
            NSApp.activate(ignoringOtherApps: true)
            Task {
                let v = await AVCaptureDevice.requestAccess(for: .video)
                // İzin beklerken panel kapandıysa kamera kendiliğinden açılmasın.
                if !v { durum = .izinYok } else if istendi { baslat() }
            }
        default: durum = .izinYok
        }
    }
    private func baslat() {
        if oturum.inputs.isEmpty {
            guard let k = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified) ?? AVCaptureDevice.default(for: .video),
                  let g = try? AVCaptureDeviceInput(device: k), oturum.canAddInput(g) else { durum = .kameraYok; return }
            oturum.addInput(g)
        }
        let o = oturum
        kuyruk.async { o.startRunning() }
        durum = .acik
    }
    /// Panel kapanınca da çağrılır: kamera ışığı söner.
    func durdur() {
        istendi = false
        guard durum == .acik else { return }
        durum = .kapali
        let o = oturum
        kuyruk.async { o.stopRunning() }
    }
}

private struct KameraOnizleme: NSViewRepresentable {
    let oturum: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let v = NSView(), k = AVCaptureVideoPreviewLayer(session: oturum)
        k.videoGravity = .resizeAspectFill
        if let b = k.connection, b.isVideoMirroringSupported {
            b.automaticallyAdjustsVideoMirroring = false
            b.isVideoMirrored = true
        }
        v.layer = k
        v.wantsLayer = true
        return v
    }
    func updateNSView(_ v: NSView, context: Context) {}
}

struct AynaGorunumu: View {
    @ObservedObject var ayna: Ayna
    var body: some View {
        switch ayna.durum {
        case .acik:
            KameraOnizleme(oturum: ayna.oturum)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    Button { ayna.durdur() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 16)) }
                        .buttonStyle(.plain).padding(5).accessibilityLabel("Kamerayı kapat")
                }
        case .izinYok: durum("Kamera izni kapalı", "Ayarları aç") { ayarAc("Privacy_Camera") }
        case .kameraYok: durum("Kamera bulunamadı", "Yeniden dene") { ayna.ac() }
        case .kapali: durum("Kamera kapalı", "Aynayı aç") { ayna.ac() }
        }
    }
    private func durum(_ metin: String, _ dugme: String, _ is_: @escaping () -> Void) -> some View {
        VStack(spacing: 6) {
            Bilgi(simge: "person.crop.square", metin: metin)
            Button(dugme, action: is_).controlSize(.small)
        }
    }
}
