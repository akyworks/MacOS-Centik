// Pratik araçlar: disk çıkarma, son indirilenler, ses çıkışı seçimi, mikrofon kapatma, koyu görünüm. İnternete çıkmaz.

import AppKit
import AudioToolbox
import CoreAudio
import SwiftUI

// MARK: - Harici diskler

@MainActor
final class Diskler: ObservableObject {
    struct Disk: Identifiable, Equatable { let url: URL, ad: String, bos: Int64, toplam: Int64; var id: URL { url } }
    @Published private(set) var liste: [Disk] = []
    @Published private(set) var cikariliyor: URL?
    @Published private(set) var mesaj: String?

    func tazele() {
        let k: Set<URLResourceKey> = [.volumeNameKey, .volumeIsInternalKey, .volumeIsEjectableKey, .volumeIsLocalKey, .volumeIsRootFileSystemKey,
                                      .volumeAvailableCapacityKey, .volumeTotalCapacityKey]
        let yeni = (FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: Array(k), options: .skipHiddenVolumes) ?? []).compactMap { u -> Disk? in
            guard let v = try? u.resourceValues(forKeys: k), v.volumeIsRootFileSystem != true, v.volumeIsLocal == true,
                  v.volumeIsInternal == false || v.volumeIsEjectable == true else { return nil }
            return Disk(url: u, ad: v.volumeName ?? u.lastPathComponent, bos: Int64(v.volumeAvailableCapacity ?? 0), toplam: Int64(v.volumeTotalCapacity ?? 0))
        }
        if yeni != liste { liste = yeni }
    }
    /// Zorlamaz: disk kullanılıyorsa macOS çıkarmayı reddeder, disk takılı kalır.
    func cikar(_ d: Disk) async {
        guard cikariliyor == nil else { return }
        cikariliyor = d.url
        let hata = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            FileManager.default.unmountVolume(at: d.url, options: [.allPartitionsAndEjectDisk, .withoutUI]) { c.resume(returning: $0 != nil) }
        }
        cikariliyor = nil
        tazele()
        let m = hata ? "“\(d.ad)” kullanılıyor, çıkarılamadı" : "“\(d.ad)” çıkarıldı, sökebilirsin"
        mesaj = m
        Task { try? await Task.sleep(for: .seconds(6)); if mesaj == m { mesaj = nil } }
    }
}

struct DiskGorunumu: View {
    @ObservedObject var diskler: Diskler
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if diskler.liste.isEmpty {
                Bilgi(simge: "externaldrive", metin: diskler.mesaj ?? "Takılı harici disk yok")
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(diskler.liste) { d in
                            HStack(spacing: 10) {
                                Cubuk(ad: d.ad, deger: d.bos.formatted(.byteCount(style: .file).locale(Locale(identifier: "tr_TR"))) + " boş",
                                      yuzde: d.toplam > 0 ? Double(d.toplam - d.bos) / Double(d.toplam) * 100 : 0).lineLimit(1)
                                Button { Task { await diskler.cikar(d) } } label: { Image(systemName: "eject.fill").font(.system(size: 14)).frame(width: 24, height: 24) }
                                    .buttonStyle(.plain).disabled(diskler.cikariliyor != nil).opacity(diskler.cikariliyor == d.url ? 0.4 : 1)
                                    .help("Güvenle çıkar").accessibilityLabel("\(d.ad) diskini çıkar")
                            }
                        }
                    }
                }
                if let m = diskler.cikariliyor != nil ? "Çıkarılıyor…" : diskler.mesaj {
                    Text(m).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
    }
}

// MARK: - Son indirilenler (yalnızca listeler, dosyalara dokunmaz)

@MainActor
final class Indirilenler: ObservableObject {
    @Published private(set) var dosyalar: [URL] = []
    @Published private(set) var izinYok = false
    private let klasor: URL
    private var mesgul = false
    init(klasor: URL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]) { self.klasor = klasor }

    func tazele() async {
        guard !mesgul else { return }
        mesgul = true
        defer { mesgul = false }
        let k = klasor
        let yeni = await Task.detached { () -> [URL]? in
            guard let d = try? FileManager.default.contentsOfDirectory(at: k, includingPropertiesForKeys: [.addedToDirectoryDateKey], options: .skipsHiddenFiles) else { return nil }
            let yarim: Set<String> = ["download", "crdownload", "part", "partial"]   // inmesi süren dosyalar
            return d.filter { !yarim.contains($0.pathExtension.lowercased()) }
                .map { ($0, (try? $0.resourceValues(forKeys: [.addedToDirectoryDateKey]))?.addedToDirectoryDate ?? .distantPast) }
                .sorted { $0.1 > $1.1 }.prefix(4).map(\.0)
        }.value
        if izinYok != (yeni == nil) { izinYok = yeni == nil }
        if dosyalar != yeni ?? [] { dosyalar = yeni ?? [] }
    }
}

struct IndirilenlerGorunumu: View {
    @ObservedObject var indirilenler: Indirilenler
    let rafaEkle: ((URL) -> Void)?
    var body: some View {
        if indirilenler.izinYok {
            VStack(spacing: 6) {
                Bilgi(simge: "lock", metin: "İndirilenler klasörüne izin yok")
                Button("Ayarları aç") { ayarAc("Privacy_FilesAndFolders") }.controlSize(.small)
            }
        } else if indirilenler.dosyalar.isEmpty {
            Bilgi(simge: "arrow.down.circle", metin: "İndirilen dosya yok")
        } else {
            VStack(alignment: .leading, spacing: 5) {
                Text("Son indirilenler").font(.system(size: 10)).foregroundStyle(.secondary)
                ForEach(indirilenler.dosyalar, id: \.self) { u in
                    HStack(spacing: 6) {
                        HStack(spacing: 6) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: 18, height: 18)
                            Text(u.lastPathComponent).font(.system(size: 11)).lineLimit(1).truncationMode(.middle)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { NSWorkspace.shared.open(u) }
                        .onDrag { NSItemProvider(object: u as NSURL) }
                        .help(u.lastPathComponent)
                        if let rafaEkle {
                            Button { rafaEkle(u) } label: { Image(systemName: "tray.and.arrow.down").font(.system(size: 11)) }
                                .buttonStyle(.plain).foregroundStyle(.secondary).help("Rafa ekle").accessibilityLabel("Rafa ekle")
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Ses aygıtları

private enum Aygit {
    static func adres(_ s: AudioObjectPropertySelector, _ k: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: k, mElement: kAudioObjectPropertyElementMain)
    }
    static let sistem = AudioObjectID(kAudioObjectSystemObject)
    static func oku<T: BitwiseCopyable>(_ o: AudioObjectID, _ a: AudioObjectPropertyAddress, _ ilk: T) -> T? {
        var a = a, v = ilk, b = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &b, &v) == noErr ? v : nil
    }
    @discardableResult
    static func yaz<T: BitwiseCopyable>(_ o: AudioObjectID, _ a: AudioObjectPropertyAddress, _ deger: T) -> Bool {
        var a = a, v = deger
        return AudioObjectSetPropertyData(o, &a, 0, nil, UInt32(MemoryLayout<T>.size), &v) == noErr
    }
    static func ayarlanir(_ o: AudioObjectID, _ a: AudioObjectPropertyAddress) -> Bool {
        var a = a, w: DarwinBoolean = false
        return AudioObjectHasProperty(o, &a) && AudioObjectIsPropertySettable(o, &a, &w) == noErr && w.boolValue
    }
    static func ad(_ o: AudioObjectID) -> String {
        var a = adres(kAudioObjectPropertyName), v: Unmanaged<CFString>?, b = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(o, &a, 0, nil, &b, &v) == noErr, let v else { return "Adsız aygıt" }
        return v.takeRetainedValue() as String
    }
    static func cikislar() -> [AudioDeviceID] {
        var a = adres(kAudioHardwarePropertyDevices), b: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(sistem, &a, 0, nil, &b) == noErr, b > 0 else { return [] }
        var d = [AudioDeviceID](repeating: 0, count: Int(b) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(sistem, &a, 0, nil, &b, &d) == noErr else { return [] }
        return d.filter { x in
            var s = adres(kAudioDevicePropertyStreams, kAudioDevicePropertyScopeOutput), n: UInt32 = 0
            return AudioObjectGetPropertyDataSize(x, &s, 0, nil, &n) == noErr && n > 0 && oku(x, adres(kAudioDevicePropertyIsHidden), UInt32(0)) != 1
        }
    }
}

@MainActor
final class SesCikisi: ObservableObject {
    struct Secenek: Identifiable, Equatable { let id: AudioDeviceID, ad: String }
    @Published private(set) var liste: [Secenek] = []
    @Published private(set) var secili: AudioDeviceID = 0
    func tazele() {
        let l = Aygit.cikislar().map { Secenek(id: $0, ad: Aygit.ad($0)) }
        let s = Aygit.oku(Aygit.sistem, Aygit.adres(kAudioHardwarePropertyDefaultOutputDevice), AudioDeviceID(0)) ?? 0
        if l != liste { liste = l }
        if s != secili { secili = s }
    }
    func sec(_ id: AudioDeviceID) {
        Aygit.yaz(Aygit.sistem, Aygit.adres(kAudioHardwarePropertyDefaultOutputDevice), id)
        tazele()
    }
}

struct CikisMenusu: View {
    @ObservedObject var cikis: SesCikisi
    var body: some View {
        Menu {
            Picker("Ses çıkışı", selection: Binding(get: { cikis.secili }, set: { cikis.sec($0) })) {
                ForEach(cikis.liste) { Text($0.ad).tag($0.id) }
            }.pickerStyle(.inline)
        } label: { Image(systemName: "hifispeaker.fill") }
            .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .help("Sesin nereden çıkacağını seç").accessibilityLabel("Ses çıkışı seç")
    }
}

/// Varsayılan mikrofonu susturur. Başka bir mikrofonu özellikle seçmiş uygulamaları etkilemez.
@MainActor
final class Mikrofon: ObservableObject {
    @Published private(set) var kapali = false
    @Published private(set) var var_ = true
    private var bizKapattik: AudioDeviceID?
    private var eskiDuzey: Float32 = 0.5
    private let susAdres = Aygit.adres(kAudioDevicePropertyMute, kAudioDevicePropertyScopeInput)
    private let duzeyAdres = Aygit.adres(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, kAudioDevicePropertyScopeInput)
    private var aygit: AudioDeviceID? {
        Aygit.oku(Aygit.sistem, Aygit.adres(kAudioHardwarePropertyDefaultInputDevice), AudioDeviceID(0)).flatMap { $0 == 0 ? nil : $0 }
    }
    private func durum(_ d: AudioDeviceID) -> Bool? {
        if Aygit.ayarlanir(d, susAdres) { return Aygit.oku(d, susAdres, UInt32(0)) == 1 }
        if Aygit.ayarlanir(d, duzeyAdres) { return Aygit.oku(d, duzeyAdres, Float32(0)) == 0 }
        return nil   // bu mikrofon dışarıdan susturulamıyor
    }
    func tazele() {
        let d = aygit.flatMap(durum)
        if var_ != (d != nil) { var_ = d != nil }
        if kapali != (d ?? false) { kapali = d ?? false }
    }
    func degistir() {
        guard let d = aygit, let k = durum(d) else { tazele(); return }
        ayarla(d, !k)
        bizKapattik = k ? nil : d
        tazele()   // düğme isteneni değil, aygıtın gerçek durumunu gösterir
    }
    private func ayarla(_ d: AudioDeviceID, _ sus: Bool) {
        if Aygit.ayarlanir(d, susAdres) { Aygit.yaz(d, susAdres, UInt32(sus ? 1 : 0)) } else if sus {
            eskiDuzey = Aygit.oku(d, duzeyAdres, Float32(0.5)) ?? 0.5
            Aygit.yaz(d, duzeyAdres, Float32(0))
        } else { Aygit.yaz(d, duzeyAdres, max(eskiDuzey, 0.1)) }
    }
    /// Özellik kapanınca ya da Çentik'ten çıkınca: düğmesi görünmeyen, susturulmuş mikrofon bırakmaz.
    func birak() {
        if let d = bizKapattik { ayarla(d, false); bizKapattik = nil; tazele() }
    }
}

struct MikrofonDugmesi: View {
    @ObservedObject var mikrofon: Mikrofon
    var body: some View {
        Button { mikrofon.degistir() } label: {
            Image(systemName: mikrofon.kapali ? "mic.slash.fill" : "mic.fill").foregroundStyle(mikrofon.kapali ? .red : .primary)
        }
        .font(.system(size: 12, weight: .medium)).buttonStyle(.plain)
        .disabled(!mikrofon.var_).opacity(mikrofon.var_ ? 1 : 0.35)
        .help(!mikrofon.var_ ? "Bu mikrofon buradan kapatılamıyor" : mikrofon.kapali ? "Mikrofon kapalı, açmak için tıkla" : "Mikrofonu kapat")
        .accessibilityLabel(mikrofon.kapali ? "Mikrofonu aç" : "Mikrofonu kapat")
    }
}

// MARK: - Koyu / açık görünüm

struct GorunumDugmesi: View {
    @State private var izinYok = false
    var body: some View {
        Button {
            if izinYok { izinYok = false; ayarAc("Privacy_Automation"); return }
            Task {
                izinYok = await Task.detached {
                    let p = Process(), e = Pipe()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                    p.arguments = ["-e", "tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode"]
                    p.standardOutput = FileHandle.nullDevice; p.standardError = e
                    guard (try? p.run()) != nil else { return false }
                    let h = String(decoding: e.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    p.waitUntilExit()
                    return h.contains("-1743")
                }.value
            }
        } label: { Image(systemName: izinYok ? "lock.fill" : "circle.lefthalf.filled") }
            .font(.system(size: 12, weight: .medium)).buttonStyle(.plain)
            .help(izinYok ? "İzin kapalı, ayarları açmak için tıkla" : "Koyu / açık görünüm").accessibilityLabel("Koyu ya da açık görünüme geç")
    }
}
