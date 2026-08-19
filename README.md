# 📸 Gallery Vault Mobile (`galeri_tool_for_you`)

<p align="center">
  <img src="assets/icon/app_icon.jpeg" width="120" height="120" alt="Gallery Vault Icon" style="border-radius: 24px;" />
</p>

<p align="center">
  <strong>Məxfi, təhlükəsiz və Offline-First prinsipli fərdi qalereya təmizləmə və özəl server arxivləşdirmə tətbiqi.</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.x-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20iOS-success?style=for-the-badge" alt="Platforms" />
  <img src="https://img.shields.io/badge/State_Management-Riverpod-blueviolet?style=for-the-badge" alt="Riverpod" />
  <img src="https://img.shields.io/badge/Storage-SQLite%20(Offline--First)-003B57?style=for-the-badge&logo=sqlite&logoColor=white" alt="SQLite" />
  <img src="https://img.shields.io/badge/Backend-FastAPI%20Self--Hosted-009688?style=for-the-badge&logo=fastapi&logoColor=white" alt="FastAPI" />
  <img src="https://img.shields.io/badge/License-Non--Commercial-orange?style=for-the-badge" alt="License" />
</p>

---

## 📖 Məzmun
- [Haqqında və Məqsəd](#-haqqında-və-məqsəd)
- [Arxitektura və İş Sxemi](#-arxitektura-və-iş-sxemi)
- [Əsas Xüsusiyyətlər](#-əsas-xüsusiyyətlər)
- [Texnologiyalar](#-texnologiyalar)
- [Layihə Strukturu](#-layihə-strukturu)
- [Quraşdırma və İşə Salma](#-quraşdırma-və-işə-salma)
- [Təhlükəsizlik və Məxfilik](#-təhlükəsizlik-və-məxfilik)
- [Töhfə (Contributing)](#-töhfə-contributing)
- [Lisenziya](#-lisenziya)

---

## 🎯 Haqqında və Məqsəd

**Gallery Vault Mobile** smartfonunuzda yığılan yüzlərlə və minlərlə media faylını (şəkil və videoları) üçüncü tərəf bulud şirkətlərinə (Google Photos, iCloud və s.) abunə haqqı ödəmədən və məlumatlarınızı kənar serverlərə ötürmədən təmizləmək və fərdi **FastAPI Ev Serverinizə (Home Server)** təhlükəsiz arxivləmək üçün hazırlanmışdır.

Tətbiq istifadəçiyə intuitiv **kart sürüşdürmə (Tinder-style Swiper)** interfeysi təqdim edir, hər bir media üçün anında qərar verməyə imkan yaradır və yerli cihazda yaddaş boşaltmaq üçün 45 günlük ağıllı təmizləmə sistemi təklif edir.

---

## 🏗️ Arxitektura və İş Sxemi

Tətbiq **100% Offline-First** arxitektura üzərində qurulmuşdur. Şəkilləri çeşidləyərkən internet bağlantısı tələb olunmur; qərarlar cihazın daxili **SQLite** bazasında saxlanılır və əlaqə yarandıqda arxa planda sinxronlaşdırılır.

```mermaid
flowchart TD
    A["📱 Cihaz Qalereyası (PhotoManager)"] --> B["📅 Aylıq Qruplaşdırma və Keşləmə"]
    B --> C["🃏 Swiper Ekranı (Card Swiper)"]
    
    C -->|"👈 Sola Sürüşdür"| D["🗑️ Zibil Qutusu Növbəsi (SQLite)"]
    C -->|"👉 Sağa Sürüşdür"| E["☁️ Arxiv Növbəsi (SQLite)"]
    C -->|"👆 Yuxarı Sürüşdür"| F["✨ Saxla / Toxunma"]
    C -->|"↩️ Geri Al"| G["🔄 Əvvəlki Qərarı Bərpa Et"]

    D --> H["⚠️ Toplu Təsdiqləmə və Cihazdan Təmizləmə"]
    
    E --> I["🔐 SHA-256 Heş Yoxlanışı (/vault/check-hashes)"]
    I -->|"Artıq Serverdə Mövcuddur"| J["⚡ Trafiksiz Dərhal Sinxron Qeyd Et"]
    I -->|"Yeni Fayldır"| K["🚀 FastAPI Serverə Yükləmə (Chunk / Multi-part)"]

    K --> L["💾 Serverdə Arxivləndi"]
    L -->|"45+ Gün Keçdikdən Sonra"| M["🧹 Yaddaş Təmizləmə Təklifi (Smart Space Saver)"]
```

---

## ✨ Əsas Xüsusiyyətlər

### 🃏 1. Kart Sürüşdürmə (Tinder-Style Swiper) İdarəetməsi
* **👈 Sola Sürüşdür:** Media faylı silinmə növbəsinə atılır (cihazdan dərhal silinmir, təhlükəsizlik üçün təsdiq gözləyir).
* **👉 Sağa Sürüşdür:** Fayl şəxsi serverinizə arxivlənmək üçün növbəyə alınır.
* **👆 Yuxarı Sürüşdür:** Fayla toxunulmur, qalereyada qalır və növbəti karta keçilir.
* **↩️ Geri Qaytar (Undo):** Səhvən verilmiş qərarları dərhal geri qaytarmaq imkanı.

### 🧹 2. Ağıllı 45+ Günlük Yaddaş Təmizləyicisi (Smart Space Saver)
* Serverə uğurla ehtiyat nüsxəsi çıxarılmış və üzərindən **45 gün keçmiş** media faylları aşkar edilir.
* Əsas ekranda xüsusi bildiriş banneri və ya dialoq vasitəsilə istifadəçiyə telefondakı artıq nüsxəni silmək təklif olunur.
* **Fərdi Seçim İmkanı:** İstifadəçi hansı medianı yalnız telefondan siləcəyini, hansını hər iki yerdə saxlayacağını özü təyin edir.
* Telefondan silinsə belə, serverdəki nüsxə toxunulmaz qalır və istənilən vaxt tətbiq daxilindən izlənə və ya geri yüklənə bilər.

### ⚡ 3. Ağıllı Deduplikasiya (SHA-256)
* Yükləmədən əvvəl faylın SHA-256 heşi serverdəki indekslə yoxlanılır.
* Serverdə olan fayllar yenidən yüklənmir, dərhal arxivlənmiş statusu alır (Şəbəkə və batareya qənaəti).

### 🔔 4. Fərdiləşdirilə Bilən Xatırlatmalar və Bildirişlər
* Çoxsaylı fərdi vaxt xatırlatmaları (məsələn, hər gün 12:00, 21:00).
* Qalereyada yeni çəkilmiş və çeşidlənməmiş medianın sayı müəyyən limiti (20, 50, 100) keçdikdə xəbərdarlıq.
* Sınaq düyməsi ilə dərhal bildirişləri test etmə imkanı.

### 🎥 5. Zəngin Media İcmalı və Video Oynadıcı
* Şəkilləri böyüdüb-kiçiltmə (InteractiveViewer).
* Serverdəki və ya lokal videoları daxili Video Player ilə izləmə və yayım dəstəyi.
* Server miniatürlərinin (Thumbnails) dinamik keşlənməsi.

---

## 💻 Texnologiyalar

| Sahə | Texnologiya / Kitabxana | Təyinatı |
|---|---|---|
| **Framework** | [Flutter](https://flutter.dev) (SDK >=3.0.0) | Kross-platform mobil UI |
| **State Management** | [Flutter Riverpod](https://pub.dev/packages/flutter_riverpod) (v2.4+) | Reaktiv və etibarlı vəziyyət idarəetməsi |
| **Lokal Baza** | [SQLite](https://pub.dev/packages/sqflite) & [path_provider](https://pub.dev/packages/path_provider) | Oflayn növbə və əməliyyat jurnalı |
| **Şəbəkə / API** | [Dio](https://pub.dev/packages/dio) | HTTP Client, Interceptors, Timeout & Chunk Uploads |
| **Qalereya İdarəsi** | [photo_manager](https://pub.dev/packages/photo_manager) | Cihaz qalereyasına birbaşa və sürətli çıxış |
| **Swiper UI** | [flutter_card_swiper](https://pub.dev/packages/flutter_card_swiper) | Kart sürüşdürmə animasiyaları |
| **Bildirişlər** | [flutter_local_notifications](https://pub.dev/packages/flutter_local_notifications) | Yerli bildiriş və xatırlatma sistemi |
| **Media Player** | [video_player](https://pub.dev/packages/video_player) | Daxili video oynatma dəstəyi |
| **Kriptoqrafiya** | [crypto](https://pub.dev/packages/crypto) | SHA-256 fayl heş generasiyası |

---

## 📁 Layihə Strukturu

```
lib/
├── core/
│   ├── api/
│   │   ├── api_client.dart          # Dio konfiqurasiyası, Interceptors, X-Auth-Token idarəsi
│   │   └── api_endpoints.dart       # Bütün REST API endpoint sabitləri
│   ├── database/
│   │   ├── app_database.dart        # SQLite verilənlər bazası bağlantısı və cədvəllər
│   │   └── queue_repository.dart    # Növbə elementlərinin (QueueItems) CRUD əməliyyatları
│   ├── services/
│   │   ├── notification_service.dart # Yerli bildirişlərin qurulması və idarəsi
│   │   └── upload_service.dart       # Arxivə yükləmə, heş yoxlanışı və sinxronizasiya
│   ├── theme/
│   │   ├── app_colors.dart          # Dizayn sistemi rəng palitrası
│   │   └── app_spacing.dart         # Ölçü, boşluq və radius standartları
│   └── utils/
│       ├── hash_util.dart           # SHA-256 heşləmə köməkçisi
│       └── media_cache.dart         # Qalereya miniatürlərinin keş mexanizmi
├── features/
│   ├── gallery_swiper/
│   │   ├── controllers/             # Swiper və qalereya yükləmə kontrollerləri
│   │   ├── models/                  # PhotoItem və QueueItem məlumat modelləri
│   │   ├── screens/                 # Əsas Swiper qalereya ekranı
│   │   └── widgets/                 # Təmizləmə dialoqları, media izləyici, vərəqələr
│   ├── settings/
│   │   └── screens/                 # Server URL, Token və Bildiriş tənzimləmələri
│   └── trash_queue/
│       └── screens/                 # Zibil qutusuna atılmış medianın yekun təsdiq ekranı
└── main.dart                        # Tətbiqin giriş nöqtəsi və əsas provider konfiqurasiyası
```

---

## 🚀 Quraşdırma və İşə Salma

### Tələblər:
* [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.0.0 və ya daha yüksək)
* Android Studio / Xcode
* Eyni şəbəkədə və ya VPN (məs. Tailscale) üzərindən əlçatan olan **Gallery Vault FastAPI Server**

### 1. Repozitoriyanı klonlayın:
```bash
git clone https://github.com/your-username/galeri_tool_for_you.git
cd galeri_tool_for_you
```

### 2. Asılılıqları quraşdırın:
```bash
flutter pub get
```

### 3. Tətbiqi işə salın:
```bash
# Debug rejimində işə salmaq üçün:
flutter run

# Release APK yaratmaq üçün:
flutter build apk --release
```

### 4. Server Qoşulmasını Tənzimləyin:
1. Tətbiqi açın və yuxarı sağ küncdəki **⚙️ Sazlamalar** ikonuna toxunun.
2. Serverinizin ünvanını daxil edin (Məsələn: `http://192.168.1.100:7788` və ya fərdi domeniniz).
3. Serverdə təyin etdiyiniz təhlükəsizlik açarını (`X-Auth-Token`) daxil edin.
4. **"Yadda Saxla və Bağlantını Yoxla"** düyməsini sıxaraq əlaqənin və tokenin doğruluğunu təsdiq edin.

---

## 🔒 Təhlükəsizlik və Məxfilik

* **Heç bir kənar analitika və izləmə yoxdur:** Məlumatlarınız heç vaxt 3-cü tərəf reklam və ya analitika şəbəkələrinə göndərilmir.
* **Token İlə Qorunan API:** Hər bir sorğu `X-Auth-Token` başlığı (header) ilə server tərəfindən yoxlanılır.
* **Təhlükəsiz Silmə:** Telefondan şəkillər yalnız istifadəçi **Zibil Qutusu İcmalı** ekranında xüsusi təsdiq verdikdə silinir.
* **Məxfi Konfiqurasiya:** Layihədə heç bir real IP və ya xüsusi API açarı saxlanılmır; bütün konfiqurasiyalar tətbiqdaxili sazlamalar bölməsindən tənzimlənir.

---

## 🤝 Töhfə (Contributing)

Töhfələriniz layihəni daha da gücləndirir! 

1. Layihəni Fork edin (`Fork`).
2. Yeni xüsusiyyət budağı (feature branch) yaradın:
   ```bash
   git checkout -b feature/YeniXususiyyet
   ```
3. Dəyişikliklərinizi commit edin:
   ```bash
   git commit -m 'feat: Yeni xüsusiyyət əlavə edildi'
   ```
4. Budağınızı göndərin (Push):
   ```bash
   git push origin feature/YeniXususiyyet
   ```
5. **Pull Request** açın.

---

## 📄 Lisenziya

Bu layihə **Qeyri-Kommersiya (Non-Commercial)** lisenziyası altında yayımlanır. Fərdi və təhsil məqsədli istifadə üçün sərbəstdir, lakin müəllifin icazəsi olmadan layihənin kommersiya/ticari məqsədlərlə istifadəsi qadağandır. Ətraflı məlumat üçün [LICENSE](LICENSE) faylına baxa bilərsiniz.

