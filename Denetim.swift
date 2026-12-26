// Ses, ekran ve klavye parlaklığı kaydırıcıları. İnternete çıkmaz, izin istemez.
// Parlaklıklar Apple'ın belgelemediği iç bileşenlerle ayarlanır (DisplayServices, CoreBrightness);
// bir macOS güncellemesinde kaybolurlarsa ilgili satır "yok" görünür, uygulama çökmez.

import AppKit
import AudioToolbox
import CoreAudio
import SwiftUI

// MARK: - Ses (varsayılan çıkış aygıtı)

private enum Ses {
    static var aygit: AudioDeviceID? {
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var d = AudioDeviceID(0), b = UInt32(MemoryLayout<AudioDeviceID>.size)
        return AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &b, &d) == noErr && d != 0 ? d : nil
    }
    private static func adres(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    }
    private static func oku<T: BitwiseCopyable>(_ s: AudioObjectPropertySelector, _ ilk: T) -> T? {
        guard let d = aygit else { return nil }
        var a = adres(s), w: DarwinBoolean = false, v = ilk, b = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(d, &a), AudioObjectIsPropertySettable(d, &a, &w) == noErr, w.boolValue,
              AudioObjectGetPropertyData(d, &a, 0, nil, &b, &v) == noErr else { return nil }
        return v
    }
    private static func yaz<T: BitwiseCopyable>(_ s: AudioObjectPropertySelector, _ deger: T) {
        guard let d = aygit else { return }
        var a = adres(s), v = deger
        AudioObjectSetPropertyData(d, &a, 0, nil, UInt32(MemoryLayout<T>.size), &v)
    }
    /// Sesi buradan ayarlanamayan aygıtta (ör. bazı HDMI ekranlar) nil.
    static var duzey: Double? { oku(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(0)).map(Double.init) }
    static func duzeyYaz(_ v: Double) { yaz(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, Float32(v)) }
    static var sessiz: Bool { oku(kAudioDevicePropertyMute, UInt32(0)) == 1 }
    static func sessizYaz(_ v: Bool) { yaz(kAudioDevicePropertyMute, UInt32(v ? 1 : 0)) }
}

// MARK: - Ekran (yalnızca Mac'in kendi ekranı)

private enum Ekran {
    private typealias Oku = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias Yaz = @convention(c) (UInt32, Float) -> Int32
    nonisolated(unsafe) private static let kitaplik = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)
    private static let oku = kitaplik.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: Oku.self) }
    private static let yaz = kitaplik.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: Yaz.self) }
    private static var yerlesik: CGDirectDisplayID? {
        var d = [CGDirectDisplayID](repeating: 0, count: 16), n: UInt32 = 0
        CGGetOnlineDisplayList(16, &d, &n)
        return d.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 }
    }
    static var duzey: Double? {
        var v: Float = 0
        guard let oku, yaz != nil, let e = yerlesik, oku(e, &v) == 0 else { return nil }
        return Double(v)
    }
    static func duzeyYaz(_ v: Double) { if let yaz, let e = yerlesik { _ = yaz(e, Float(v)) } }
}

// MARK: - Klavye ışığı

@MainActor
private enum Klavye {
    private typealias Oku = @convention(c) (AnyObject, Selector, UInt64) -> Float
    private typealias Yaz = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
    private static let okuSec = NSSelectorFromString("brightnessForKeyboard:"), yazSec = NSSelectorFromString("setBrightness:forKeyboard:")
    private static let istemci: NSObject? = {
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_LAZY) != nil,
              let o = (NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type)?.init(),
              o.responds(to: okuSec), o.responds(to: yazSec) else { return nil }
        return o
    }()
    private static let kimlik: UInt64? = {
        let s = NSSelectorFromString("copyKeyboardBacklightIDs")
        guard let o = istemci, o.responds(to: s) else { return nil }
        return (o.perform(s)?.takeRetainedValue() as? [NSNumber])?.first?.uint64Value
    }()
    static var duzey: Double? {
        guard let o = istemci, let k = kimlik else { return nil }
        return Double(unsafeBitCast(o.method(for: okuSec), to: Oku.self)(o, okuSec, k))
    }
    static func duzeyYaz(_ v: Double) {
        guard let o = istemci, let k = kimlik else { return }
        _ = unsafeBitCast(o.method(for: yazSec), to: Yaz.self)(o, yazSec, Float(v), k)
    }
}

// MARK: - Durum ve görünüm

@MainActor
final class Denetim: ObservableObject {
    @Published private(set) var ses: Double?
    @Published private(set) var sessiz = false
    @Published private(set) var ekran: Double?
    @Published private(set) var klavye: Double?

    /// Klavye tuşlarıyla yapılan değişiklikleri de yakalar.
    func tazele() {
        let s = Ses.duzey, m = Ses.sessiz, e = Ekran.duzey, k = Klavye.duzey
        if s != ses { ses = s }
        if m != sessiz { sessiz = m }
        if e != ekran { ekran = e }
        if k != klavye { klavye = k }
    }
    func sesAyarla(_ v: Double) {
        ses = v
        Ses.duzeyYaz(v)
        if sessiz, v > 0 { sessizAyarla(false) }
    }
    func sessizAyarla(_ v: Bool) { sessiz = v; Ses.sessizYaz(v) }
    func ekranAyarla(_ v: Double) { ekran = v; Ekran.duzeyYaz(v) }
    func klavyeAyarla(_ v: Double) { klavye = v; Klavye.duzeyYaz(v) }
}

struct DenetimGorunumu: View {
    @ObservedObject var denetim: Denetim
    let cikis: SesCikisi?
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
            satir("Ses", denetim.ses, denetim.sesAyarla) {
                Button { denetim.sessizAyarla(!denetim.sessiz) } label: {
                    Image(systemName: denetim.sessiz || denetim.ses == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .foregroundStyle(denetim.sessiz ? .orange : .primary)
                }
                .buttonStyle(.plain).disabled(denetim.ses == nil)
                .help(denetim.sessiz ? "Sesi aç" : "Sesi kapat").accessibilityLabel(denetim.sessiz ? "Sesi aç" : "Sesi kapat")
            }
            if let cikis { CikisMenusu(cikis: cikis) }
            }
            // Ekran tamamen kararıp kullanıcı kaybolmasın diye en az %5.
            satir("Ekran parlaklığı", denetim.ekran, denetim.ekranAyarla, en: 0.05) { Image(systemName: "sun.max.fill") }
            satir("Klavye parlaklığı", denetim.klavye, denetim.klavyeAyarla) { Image(systemName: "keyboard") }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    private func satir<S: View>(_ ad: String, _ deger: Double?, _ yaz: @escaping (Double) -> Void, en: Double = 0, @ViewBuilder simge: () -> S) -> some View {
        HStack(spacing: 8) {
            simge().font(.system(size: 13)).frame(width: 20)
            Slider(value: Binding(get: { min(max(deger ?? en, en), 1) }, set: yaz), in: en...1)
                .controlSize(.small).disabled(deger == nil).accessibilityLabel(ad)
            Text(deger.map { "%\(Int(($0 * 100).rounded()))" } ?? "yok")
                .font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary).frame(width: 36, alignment: .trailing)
        }
        .help(ad)
    }
}
