# Jerb-DpiDiscord — Claude Code için proje notları

Bu dosya, projeyi geliştiren Claude oturumlarının bağlamı kaybetmemesi için yazıldı. Her oturumun başında oku.
Proje sahibiyle **Türkçe** konuş. Kod yazmıyor; değişiklikleri sen yapıp açıklıyorsun.

## Proje ne yapıyor

Türkiye'de engelli Discord'u **oyunlarla çakışmadan** kullanmak için Windows sistem tepsisinde çalışan başlatıcı.

- **GoodbyeDPI** (WinDivert sürücüsüyle) çalışırken bazı oyunların hile koruması ve ping düşürücüler (LagoFast vb.) çakışıyor.
- **ByeDPI** (`ciadpi.exe`) sürücüsüz bir SOCKS5 proxy, oyunları etkilemiyor. Ama **Discord'un güncelleyicisi proxy'yi kullanmıyor** (`--proxy-server`, ortam değişkenleri, Windows proxy ayarı, `SKIP_HOST_UPDATE` hiçbiri işe yaramadı — bunlar denendi).
- Çözüm: Açılışta GoodbyeDPI'ı birkaç saniye (sadece Discord adreslerine, `--blacklist`) aç → Discord'u ByeDPI proxy'siyle aç → güncelleme kontrolü bitince GoodbyeDPI'ı ve sürücüsünü kapat → Discord ByeDPI ile çalışmaya devam eder.

## Dosyalar

```
Baslat.bat                  ← byedpi\discord.ps1'i gizli başlatır
byedpi\discord.ps1          ← bütün mantık (~1600 satır PowerShell 5.1, WinForms tepsi uygulaması)
byedpi\ciadpi.exe           ← ByeDPI 17.3 x86_64 (MIT)
goodbyedpi\goodbyedpi.exe   ← GoodbyeDPI 0.2.3rc3 x86_64 (Apache 2.0) + WinDivert.dll/WinDivert64.sys (LGPLv3)
goodbyedpi\discord.txt      ← GoodbyeDPI'ın dokunduğu Discord alan adları (blacklist)
.github\derle.ps1           ← release zip'ini hazırlar (aşağıya bak)
.github\release-notlari.md  ← release açıklaması şablonu
README.md / README.en.md    ← Türkçe / İngilizce belgeler (ikisini birlikte güncel tut)
```

Kullanıcı tarafında oluşan dosyalar (git'e girmez, `.gitignore`'da): `byedpi\byedpi_ayar.txt`, `goodbyedpi_ayar.txt`, `goodbyedpi_modu.txt`, `sessiz_mod.txt`, `dns_sorma.txt`, `dis_goodbyedpi_kapat.txt`, `baslatici.log`. Sabit klasör: `%LocalAppData%\DiscordBaslatici\` (bulucu.ps1, yol.txt, dns_yedek.json, kısayol .lnk dosyaları).

## discord.ps1 akışı

1. Yönetici değilse kendini `-Verb RunAs` ile yeniden başlatır (`-Gizli` parametresi: bilgisayar açılışında, Discord tepsiye küçük açılır).
2. Kendi dosyalarından "internetten indirildi" işaretini kaldırır (`Unblock-File`).
3. Tepsi simgesi + menü kurulur (görev çubuğu hazır olana kadar bekler).
4. İnternet gelene kadar bekler → DNS kontrolü (sahte cevap varsa izin isteyip Cloudflare DoH'a geçer) → arka planda başka GoodbyeDPI var mı (sorar) → ByeDPI → GoodbyeDPI → Discord.
5. Zamanlayıcı (1 sn) aşamaları: `bekle` (güncelleme bitti mi: ana pencere başlığı ya da Discord'un 1080 portuna bağlanması) → `tampon` (3 sn) → `izle` (GoodbyeDPI kapalı; her dakika bağlantı testi, 30 sn'de bir arka plan GoodbyeDPI kontrolü, 6 saatte bir güncelleme kontrolü, Discord ~15 sn yoksa her şeyi kapat).
6. `bekle`'de güncelleme 20 sn'de geçmezse sıradaki GoodbyeDPI ayarına geçer (`$script:gdpiAyarlari`: GoodbyeDPI-Turkey paketinin ana ayarı + 6 Superonline alternatifi). Çalışanı `goodbyedpi_ayar.txt`'ye yazar.
7. `izle`'de bağlantı koparsa sırayla: arka plan GoodbyeDPI → DNS sahte mi → ByeDPI'ı yeniden başlat → 12 ByeDPI ayarını dene (`$script:onAyarlar`) → hiçbiri çalışmazsa **GoodbyeDPI modu**nu öner (Discord proxy'siz, GoodbyeDPI açık kalır; oyun çakışması riski kullanıcıya söylenir).

## ⚠️ Bu projede yaşanmış hatalar — tekrarlama

- **Dosya kodlaması:** `discord.ps1` **tek** UTF-8 BOM ile ve CRLF satır sonlarıyla kaydedilmeli. Bir kere çift BOM olmuştu; PowerShell ilk satırı bozuk okudu, açılışta kırmızı hatalar çıktı ve `param(-Gizli)` çalışmadı. `derle.ps1` bunu kontrol ediyor.
- **Zamanlayıcı:** Saniyelik tur bir **fonksiyon değil, scriptblock** (`$script:zamanlayiciTuru = { ... }`, `& $script:zamanlayiciTuru` ile çağrılıyor). Ayrı bir fonksiyona taşındığında, zamanlayıcıdan sonra tanımlandığı için tur hiç çalışmadı (simge sarıda kaldı, GoodbyeDPI kapanmadı). Menü ve zamanlayıcının çağırdığı **her fonksiyon onlardan önce tanımlı olmalı**.
- **Hatalar gizli:** `$ErrorActionPreference = 'SilentlyContinue'`. Hatalar görünmez; zamanlayıcı ve açılış hataları `baslatici.log`'a yazılıyor (zararsız "işlem bulunamadı" türleri filtreleniyor). Bir şey çalışmıyorsa önce kayda bak.
- **İç içe çalışma:** Zamanlayıcıda `$script:tikCalisiyor` koruması var; menü işlemleri `MenuIslemi { ... }` ile sarılı (açılış bitmeden ya da başka işlem sürerken çalışmaz). Soru pencereleri `[MesajKutusu]::Goster(...)` ile her zaman önde açılır (yoksa arkada kalıyordu). "Her şeyi kapat" ve "Programı yeniden başlat" her zaman çalışmalı.
- **Discord yönetici olarak açılmamalı:** Başlatıcı yönetici; Discord `DiscorduNormalYetkiyleAc` ile geçici bir `.lnk` üzerinden `explorer.exe` ile açılıyor. Yoksa sürükle-bırak bozuluyor, bildirime tıklayınca Discord yeniden başlıyordu.
- **Sadece kendi GoodbyeDPI'ına dokun:** `BizimGoodbyeDpi` yola bakarak ayırt eder. Kullanıcının başka GoodbyeDPI'ını sormadan kapatma.
- **WinDivert:** Açılışta `sc delete` yapma (kullanımdaki sürücü "silinmek üzere" kalıp 1058 hatası veriyor). Ayarlar arasında geçerken sadece işlemi değiştir, sürücüyü kapatma. Onarım sadece menüdeki "Sürücü hatasını onar" ile + yeniden başlatma.
- **DNS:** Kullanıcının izni olmadan DNS değiştirme (izin verildiyse `dns_yedek.json` var). Sahte adres kontrolü `AdresDiscordunMu` (162.159.* ya da Cloudflare DoH'un verdiği adresler). IPv6 DNS'i de değiştiriliyor. Kullanıcılarda "Düz metne geri dön" açık kalınca kopma oluyordu.
- **Proxy'siz Discord kontrolü:** Bildirime tıklayınca Windows anlık proxy'siz bir kopya açıyor; bizim proxy'li Discord çalışıyorsa bunu yok say, iki kontrol üst üste görmeden yeniden başlatma.
- **Test etmeden büyük yapısal değişiklik yapma.** Değişiklikleri küçük tut ve her birini Windows'ta gerçekten çalıştırarak dene (`Baslat.bat` → simge yeşile dönmeli → kayıtta "Başlatıcı açıldı", "Zamanlayıcı çalışmaya başladı", "Discord hazır" satırları).

## Git ve sürüm kuralları

- Commit mesajları **Türkçe**, yazar `erendmrbs`.
- **Commit mesajlarına `Co-Authored-By: Claude` ya da `Claude-Session` satırı EKLEME.** Proje sahibi Claude adının geçmişte görünmesini istemiyor (bunun için geçmiş bir kere yeniden yazıldı).
- Sürüm numarası `discord.ps1` içinde `$SURUM` (`'1'`, `'1.1'`, `'2'` gibi). Etiketler `v1`, `v1.1`, `v2`. Güncelleme bildirimi GitHub'daki **en son (pre-release olmayan)** release'e bakar; `SurumCevir` "v1" = "1.0.0" sayar.
- Release dosyasının adı **her zaman `JerbDpiDiscord.zip`** (README'deki İngilizce İNDİR butonu `releases/latest/download/JerbDpiDiscord.zip` kullanıyor). Türkçe README'deki buton şu an proje sahibinin tercihiyle `releases/download/v1/JerbDpiDiscord.zip`'i gösteriyor; yeni sürümde ona sor.
- Release "pre-release" olarak işaretlenmemeli (yoksa İNDİR butonu ve güncelleme bildirimi görmez).

### Yeni sürüm çıkarma

1. `discord.ps1` içinde `$SURUM`'u artır, commit + push.
2. `powershell -ExecutionPolicy Bypass -File .github\derle.ps1` → `cikti\JerbDpiDiscord.zip`, `cikti\SHA256SUMS.txt`, `cikti\Release-notlari.md`.
3. GitHub → Releases → Draft a new release → etiket `vX` (yeni oluştur) → başlık `Jerb-DpiDiscord vX` → açıklamaya `cikti\Release-notlari.md` → zip'i yükle → pre-release işaretleme → Publish.
   (`gh` kuruluysa: `gh release create vX cikti\JerbDpiDiscord.zip --title "Jerb-DpiDiscord vX" --notes-file cikti\Release-notlari.md`.)

## Müşteri sorunlarına bakarken

- İlk iş müşteriden `byedpi\baslatici.log` (menü → "Kayıtları aç") iste. ByeDPI ayarlarının başarısızlık nedenleri ("zaman aşımı", "bağlantı kesildi / sıfırlandı (engel)" vb.) orada yazıyor.
- Sık nedenler: arka planda GoodbyeDPI-Turkey'nin kendi GoodbyeDPI'ı çalışıyor (ByeDPI'ı bozuyor), DNS sahte cevap (`195.175.254.2`), WinDivert 1058, Superonline'da ByeDPI çalışmaması (→ GoodbyeDPI modu).
- Masaüstünde beliren `gcapi.dll` bu projeden değil (AnyDesk/Chrome).
