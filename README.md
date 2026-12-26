# MacOS Çentik

MacBook'un ekranındaki çentiği işe yarar hale getiren küçük bir Mac uygulaması. Fareyi çentiğe götürdüğünüzde bir panel açılır, çekince kapanır. Swift ile yazılmıştır, dış kütüphane kullanmaz.

![Fare çentiğe gidince panel açılıyor, dişliden özellikler seçiliyor](gorseller/tanitim.webp)

## Özellikler

Her özellik paneldeki dişliden tek tek açılıp kapatılır. Kapalı özellik arka planda çalışmaz.

| Özellik | Ne yapar |
|---|---|
| Müzik | Apple Music'te çalan şarkıyı gösterir; duraklatır, ileri ve geri alır |
| Ses ve parlaklık | Ses, ekran ve klavye ışığı kaydırıcıları |
| Ses çıkışı seçimi | Hoparlör, kulaklık ve ekran arasında geçiş |
| CPU, GPU, RAM | Mac'in ne kadar meşgul olduğunu gösterir |
| Kopyalama geçmişi | Son 20 metin; yalnızca bellekte tutulur, diske yazılmaz |
| Dosya rafı | Dosyaları bekletir, sürükletir, AirDrop ile gönderir |
| PDF araçları | Raftaki resimleri PDF yapar, dosyaları birleştirir; asıl dosyalar değişmez |
| Ekran görüntüsü | Seçilen bölgeyi kaydeder ve rafa koyar |
| Zamanlayıcı | Kalan süre çentiğin yanında görünür |
| Hızlı not | Kendiliğinden kaydedilen tek sayfalık not |
| Tarih hesaplayıcı | Bir tarihe gün, hafta ya da ay ekler; tatilleri hesaba katmaz |
| Kamera aynası | Yalnızca önizleme; görüntü kaydedilmez |
| Disk çıkarma | Harici diskin boş alanını gösterir, güvenle çıkarır |
| Son indirilenler | İndirilenler klasöründeki son dört dosya |
| Mikrofon düğmesi | Varsayılan mikrofonu kapatır ve açar |
| Koyu görünüm, uyanık tutma, Wi-Fi durumu | Üst şeritte küçük düğmeler |
| Gemini kullanımı | Google'ın `agy` programı kuruluysa kalan kotayı gösterir |

![MacOS Çentik paneli](gorseller/panel.png)

## İndir ve kur

**[MacOS-Centik.dmg dosyasını indirin](https://github.com/akyworks/MacOS-Centik/releases/latest/download/MacOS-Centik.dmg)**

1. İnen dosyayı açın, **MacOS Çentik** simgesini yanındaki **Applications** (Uygulamalar) klasörüne sürükleyin.
2. Uygulamalar klasöründen MacOS Çentik'i açın. Mac, internetten indirildiğini söylerse **Aç** deyin.
3. Fareyi ekranın üstündeki çentiğe götürün; panel açılır. Dişliden istediğiniz özellikleri seçin.

Uygulama Dock'ta görünmez, bu normaldir. Kapatmak için paneldeki dişliye, sonra **Çentik'ten çık** düğmesine basın. Mac'le birlikte açılmasını isterseniz aynı sayfadaki **Mac açılınca başlat** anahtarını açın.

**Gerekenler:** M1 ya da daha yeni işlemcili, ekranında çentik olan bir MacBook ve macOS 14 ya da sonrası. Intel işlemcili ya da çentiksiz Mac'lerde çalışmaz.

**Güncelleme:** Uygulama kendini güncellemez. Yeni sürümü [Sürümler](https://github.com/akyworks/MacOS-Centik/releases) sayfasından indirip eskisinin üzerine kopyalayın.

**Kaldırma:** Uygulamadan çıkın ve Uygulamalar klasöründen Çöp Sepeti'ne taşıyın.

## Kaynak koddan derleme

Xcode ya da Xcode komut satırı araçları gerekir (`xcode-select --install`).

```bash
git clone https://github.com/akyworks/MacOS-Centik.git
cd MacOS-Centik
./derle.sh --kur
```

## Gizlilik

- Uygulamanın kendisi internete bağlanmaz, kullanım verisi toplamaz.
- Yalnızca "Gemini kullanımı" açılırsa bilgisayarda kurulu `agy` programını çalıştırır; o program Google'a bağlanır. Bu özellik kapalı gelir.
- Kopyalama geçmişi, şifre yöneticilerinin "saklama" diye işaretlediği metinleri almaz. Uygulama kapanınca silinir.
- Hızlı not, şifrelenmemiş düz metin olarak `~/Library/Application Support/MacOS Çentik/` içinde durur.
- Kamera, müzik, ekran kaydı ve klasör izinlerini macOS, ilgili özellik ilk kullanıldığında sorar.

## Bilinen sınırlar

- Ekran ve klavye parlaklığı, Apple'ın belgelemediği sistem bileşenleriyle ayarlanır. Bir macOS güncellemesinden sonra çalışmayabilir.
- Birleştirilen PDF'lerde elektronik imzalar geçerliliğini korumaz.
- Mikrofon düğmesi yalnızca varsayılan mikrofonu etkiler.

## Lisans

[GNU Genel Kamu Lisansı v3.0](LICENSE). Uygulama hiçbir garanti verilmeden, olduğu gibi sunulur.

AKY Works · [akyworks.com](https://akyworks.com) · iletisim@akyworks.com
