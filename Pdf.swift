// PDF araçları: resimleri PDF'e çevirir, dosyaları tek PDF'te birleştirir. Her şey bu Mac'te yapılır.
// Asıl dosyalar değişmez; sonuç ilk dosyanın yanına yeni adla yazılır, var olan dosyanın üzerine yazılmaz.

import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

enum PdfAraclari {
    enum Hata: LocalizedError {
        case desteklenmiyor(String), korumali(String), okunamadi(String), yazilamadi, resimYok
        var errorDescription: String? {
            switch self {
            case .desteklenmiyor(let a): return "\(a) PDF'e çevrilemiyor"
            case .korumali(let a): return "\(a) korumalı, birleştirilemiyor"
            case .okunamadi(let a): return "\(a) okunamadı"
            case .yazilamadi: return "PDF kaydedilemedi (klasör izni?)"
            case .resimYok: return "Rafta çevrilecek resim yok"
            }
        }
    }
    static let a4 = CGSize(width: 595.28, height: 841.89)

    static func resimMi(_ u: URL) -> Bool { UTType(filenameExtension: u.pathExtension)?.conforms(to: .image) ?? false }
    static func pdfMi(_ u: URL) -> Bool { UTType(filenameExtension: u.pathExtension)?.conforms(to: .pdf) ?? false }

    /// Her resmi ayrı bir PDF yapar; çok sayfalı TIFF çok sayfalı PDF olur.
    static func cevir(_ dosyalar: [URL]) throws -> [URL] {
        let resimler = dosyalar.filter(resimMi)
        guard !resimler.isEmpty else { throw Hata.resimYok }
        // Önce hepsi hazırlanır: biri bozuksa yarım iş kalmaz.
        let hazir = try resimler.map { ($0, try resimPdf($0)) }
        return try hazir.map { try yaz($1, yanina: $0, ad: $0.deletingPathExtension().lastPathComponent) }
    }

    /// Dosyaları verilen sırayla tek PDF yapar. Biri bile alınamıyorsa durur; eksik belge üretmez.
    static func birlestir(_ dosyalar: [URL]) throws -> URL {
        guard let ilk = dosyalar.first else { throw Hata.yazilamadi }
        let sonuc = PDFDocument()
        for u in dosyalar {
            let ad = u.lastPathComponent, belge: PDFDocument?
            if pdfMi(u) { belge = PDFDocument(url: u) } else if resimMi(u) { belge = PDFDocument(data: try resimPdf(u)) } else { throw Hata.desteklenmiyor(ad) }
            guard let belge, belge.pageCount > 0 || belge.isLocked else { throw Hata.okunamadi(ad) }
            guard !belge.isLocked, belge.allowsDocumentAssembly else { throw Hata.korumali(ad) }
            for i in 0..<belge.pageCount {
                guard let s = belge.page(at: i)?.copy() as? PDFPage else { throw Hata.okunamadi(ad) }
                sonuc.insert(s, at: sonuc.pageCount)
            }
        }
        guard let veri = sonuc.dataRepresentation() else { throw Hata.yazilamadi }
        return try yaz(veri, yanina: ilk, ad: ilk.deletingPathExtension().lastPathComponent + " (birleşik)")
    }

    private static func resimPdf(_ u: URL) throws -> Data {
        let hata = Hata.okunamadi(u.lastPathComponent)
        guard let k = CGImageSourceCreateWithURL(u as CFURL, nil), CGImageSourceGetCount(k) > 0 else { throw hata }
        let veri = NSMutableData()
        guard let t = CGDataConsumer(data: veri), let c = CGContext(consumer: t, mediaBox: nil, nil) else { throw hata }
        // Yalnızca TIFF'in kareleri sayfadır; GIF/HEIC'te ilk kare alınır.
        let tiff = (CGImageSourceGetType(k) as String?) == UTType.tiff.identifier
        for i in 0..<(tiff ? CGImageSourceGetCount(k) : 1) {
            let o = CGImageSourceCopyPropertiesAtIndex(k, i, nil) as? [CFString: Any] ?? [:]
            let yon = (o[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
            var dx = (o[kCGImagePropertyDPIWidth] as? NSNumber)?.doubleValue ?? 72
            var dy = (o[kCGImagePropertyDPIHeight] as? NSNumber)?.doubleValue ?? 72
            if dx < 1 { dx = 72 }; if dy < 1 { dy = 72 }
            let resim: CGImage?
            if yon == 1 { resim = CGImageSourceCreateImageAtIndex(k, i, nil) } else {
                // Telefon fotoğrafı: dönüklük bilgisini uygula.
                let en = max((o[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0, (o[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0)
                resim = CGImageSourceCreateThumbnailAtIndex(k, i, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: en] as CFDictionary)
                if yon >= 5 { swap(&dx, &dy) }
            }
            guard let resim else { throw hata }
            var b = CGSize(width: Double(resim.width) * 72 / dx, height: Double(resim.height) * 72 / dy)
            // A4'ten büyükse (ör. fotoğraf) oranı bozmadan A4'e sığdır.
            let sinir = b.width > b.height ? CGSize(width: a4.height, height: a4.width) : a4
            let olcek = min(1, sinir.width / b.width, sinir.height / b.height)
            b = CGSize(width: b.width * olcek, height: b.height * olcek)
            var kutu = CGRect(origin: .zero, size: b)
            c.beginPage(mediaBox: &kutu)
            c.draw(resim, in: kutu)
            c.endPage()
        }
        c.closePDF()
        return veri as Data
    }

    private static func yaz(_ veri: Data, yanina u: URL, ad: String) throws -> URL {
        let klasor = u.deletingLastPathComponent()
        for n in 1...500 {
            let h = klasor.appendingPathComponent(n == 1 ? "\(ad).pdf" : "\(ad) \(n).pdf")
            do { try veri.write(to: h, options: .withoutOverwriting); return h }
            catch CocoaError.fileWriteFileExists { continue }
            catch { throw Hata.yazilamadi }
        }
        throw Hata.yazilamadi
    }
}
