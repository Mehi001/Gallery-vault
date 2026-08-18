# 📸 Gallery Vault Mobile (`galeri_tool_for_you`)

Təhlükəsiz, məxfi və **Offline-First** prinsiplə çalışan, telefon qalereyanızı asanlıqla təmizləməyə və şəxsi ev serverinizə (Home Server) arxivləməyə imkan verən Flutter mobil tətbiqi.

---

## 🚀 Proqramın Məqsədi və Necə İşləyir?

**Gallery Vault Mobile** tətbiqi smartfonunuzdakı yüzlərlə və ya minlərlə şəkil və videonu sürətli **kart sürüşdürmə (Tinder-style Swiper)** interfeysi ilə çeşidləmək üçün hazırlanmışdır. 

Tətbiq heç bir kənar bulud (cloud) və ya 3-cü tərəf şirkət xidmətlərinə müraciət etmir. Bütün proseslər sizin yerli cihazınızda və özünüzün idarə etdiyi FastAPI Home Server-də baş verir.

```mermaid
graph TD
    A[Telefon Qalereyası] --> B[Aylıq Qruplaşdırma və Keş]
    B --> C[Swiper Ekranı]
    C -->|Sola Sürüşdür| D[Zibil Qutusu Növbəsi - SQLite]
    C -->|Sağa Sürüşdür| E[Serverə Arxiv Növbəsi - SQLite]
    C -->|Yuxarı Sürüşdür| F[Saxla / Toxunma]
    D --> G[Toplu Təsdiqlə və Cihazdan Sil]
    E --> H[SHA-256 Heş Yoxlanışı]
    H -->|Artıq Serverdə Var| I[Dərhal Sinxron Qeyd Et]
    H -->|Yeni Fayldır| J[FastAPI Serverə Yüklə / Upload]
```

---

## ✨ Əsas Funksiyalar və Xüsusiyyətlər

### 1. 🃏 Kart Sürüşdürmə (Swiper) İdarəetməsi
* 👈 **Sola Sürüşdür (Zibil Qutusu):** Şəkil və ya video silinmə növbəsinə əlavə edilir. (Təsadüfi itkilərin qarşısını almaq üçün telefondan dərhal silinmir).
* 👉 **Sağa Sürüşdür (Arxiv / Vault):** Şəkil və ya video ev serverinizə yüklənmək üçün növbəyə alınır.
* 👆 **Yuxarı Sürüşdür (Saxla):** Media faylına toxunulmur, qalereyada qalır və növbəti karta keçilir.
* ↩️ **Geri Qaytar (Undo):** Səhvən verilmiş qərarları tək toxunuşla geri almaq imkanı.

### 2. 📴 100% Offline-First Arxitektura
* Tətbiqi işlətmək üçün daimi internet və ya Wi-Fi bağlantısı **tələb olunmur**.
* Çeşidlədiyiniz bütün məlumatlar telefonun daxili **SQLite** bazasında (`queue_items`) saxlanılır.
* Yolda, təyyarədə və ya oflayn rejimdə qalereyanızı çeşidləyə, evə qayıtdıqda isə tək toxunuşla serverə sinxronlaşdıra bilərsiniz.

### 3. ⚡ Ağıllı Deduplikasiya (SHA-256 Hash)
* Yükləməyə başlamazdan əvvəl tətbiq faylların SHA-256 heş kodunu çıxarır və serverdə mövcudluğunu yoxlayır (`/api/v1/vault/check-hashes`).
* Əgər şəkil və ya video artıq serverinizdə varsa, internet/şəbəkə trafiki sərf edilmir, dərhal tamamlanmış kimi işarələnir.

### 4. 📊 Real-vaxt Yükləmə Paneli
* Yükləmə sürəti (KB/s, MB/s) və təxmini qalan vaxt (ETA).
* Detallı sinxronizasiya vərəqi (Uğurlu, Xətalı və Gözləyən faylların siyahısı).
* Böyük videolar üçün daxili Video Oynadıcı və önizləmə dəstəyi.

### 5. 🗑️ Təhlükəsiz Zibil Qutusu İdarəetməsi
* Silinməyə göndərilən medianı öncədən nəzərdən keçirmək üçün xüsusi "Zibil Qutusu İcmalı" ekranı.
* Əməliyyat yalnız istifadəçinin son təsdiqindən sonra cihazın rəsmi icazə dialoqu ilə həyata keçirilir.

### 6. 🔒 Məxfilik və Təhlükəsizlik
* Xarici izləmə, telemetriya və ya reklam modulları yoxdur.
* Bütün sorğular `X-Auth-Token` başlığı ilə qorunur.

---

## 🛠️ Layihə Strukturu

```
lib/
├── core/
│   ├── api/             # API Client (Dio), Endpoints və Server sazlamaları
│   ├── database/        # SQLite verilənlər bazası və Növbə (Queue) repositoriyası
│   ├── services/        # Yükləmə və sinxronizasiya servisi (UploadService)
│   ├── theme/           # Rəng palitrası, şriftlər və tətbiq dizayn sistemi
│   └── utils/           # SHA-256 heşləmə və media keş idarəçisi
├── features/
│   ├── gallery_swiper/  # Qalereya vərəqləmə ekranı, kontrollerlər və kart vidcetləri
│   ├── settings/        # Server IP və Təhlükəsizlik tokeni sazlama ekranı
│   └── trash_queue/     # Silinəcək şəkillərin icmalı və təsdiq ekranı
└── main.dart            # Tətbiqin giriş nöqtəsi və asılılıqların inisializasiyası
```

---

## ⚙️ Quraşdırma və İşə Salma

### Tələblər:
* Flutter SDK (3.0.0 və ya daha yuxarı)
* Android cihaz (Android 5.0+) və ya iOS cihaz (iOS 12+)
* Eyni şəbəkədə işləyən **Gallery Vault Home Server** (FastAPI)

### Addımlar:

1. **Asılılıqları yükləyin:**
   ```bash
   flutter pub get
   ```

2. **Tətbiqi işə salın:**
   ```bash
   flutter run
   ```

3. **Serveri tənzimləyin:**
   - Tətbiqdə yuxarı sağ küncdəki **Sazlamalar (Çarx)** ikonuna toxunun.
   - Ev serverinizin IP ünvanını (məsələn: `http://100.117.249.112:7788`) və təhlükəsizlik tokeninizi (`X-Auth-Token`) daxil edin.
   - **"Yadda Saxla və Bağlantını Yoxla"** düyməsini sıxaraq serverlə əlaqəni test edin.
