# WordFlow · iOS 17+

SwiftUI ve WidgetKit ile çevrimdışı İngilizce çalışın. Uygulama sunucu kullanmaz. iPhone imzası ve iki süreç arasında paylaşım cihaz testi gerektirir. İlk denemede örnek verilerle başlayın.

## Ne biliyoruz?

- [Apple hesap koşulları](https://developer.apple.com/help/account/basics/about-your-developer-account/) kişisel cihazda ücretsiz test imkânı tanıyor. Personal Team için 7 günlük profil ve cihaz başına 3 uygulama (AltStore dahil), 3 cihaz ve 10 App ID sınırını hesaba katın. GitHub'da derlemek cihaza yükleme yetkisi vermez.
- [Apple iOS yetenek tablosunda](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) App groups satırı ücretsiz Apple Developer sütununda da işaretli. 12 Aralık 2026 kontrolünde HTML’de üç sütunda da yes görüldü. Bu özellik için sırf grup kullanımı nedeniyle ücretli üyelik varsaymıyoruz. AltStore’un ana uygulama ile uzantıyı aynı yetkili gruba bağlaması ayrıca sınanmalı. Her iki bileşen de aynı gruba erişmeli. [Apple grup yapılandırması](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/).
- [AltStore Classic App IDs](https://faq.altstore.io/altstore-classic/app-ids) uzantılar için de kimlik kaydeder. WordFlow için iki kimlik payı bırakın. [AltStore kaynak kodu](https://github.com/altstoreio/AltStore/blob/develop/AltStore/Operations/FetchProvisioningProfilesOperation.swift#L414-L445) gruba takım kimliğini ekleyerek kaydetmeyi dener. Bu geliştirme dalındaki davranış yüklü sürümünüzde değişebilir. Resmi kılavuzda özel WidgetKit uzantısının çalışacağına dair garanti bulamadım.
- [Apple etkileşimli widget belgelerine](https://developer.apple.com/documentation/widgetkit/adding-interactivity-to-widgets-and-live-activities) göre standart AppIntent varsayılan olarak uzantı sürecinde çalışır. Düğmeler uygulamayı açmayı istemez. Kilit ekranı kimlik doğrulaması isteyebilir. Yenileme isteğinin kesin zamanı iOS'a bağlıdır. İlerleme varsayılan olarak elle yapılır.
- Basic ortak yetki istemez. İki ayrı yerel depo vardır. [Widget yapılandırması](https://developer.apple.com/documentation/widgetkit/making-a-configurable-widget) tek kartı elle taşıma olanağı verir. Bir diğer ücretsiz alternatif aynı sabit CSV'yi iki hedefe derleme sırasında eklemektir. Bu yöntemler dinamik eşitleme sağlamaz.
- Group yalnızca bir deneydir. App Groups yetkisi verilmiyorsa ortak JSON deposu çalışmaz. Standart alternatif ücretli Apple Developer Program ile aynı kayıtlı grubu iki hedefe atamak ve her ikisini uygun profillerle imzalamaktır. AltStore'un tekrar imzalaması bu profilleri değiştirebilir. Bu proje ücretli hesap veya sertifika gerektiren imzalama işlemini otomatikleştirmez.

## Windows → GitHub → IPA

Mevcut WordFlow deposu zaten oluşturuldu. Yeni depo açmıyorsanız ilk üç adımı atlayın. Windows üzerinde Git ve bir metin düzenleyici yeterli. Swift ve Xcode macOS çalıştırıcısında bulunur. GitHub CLI ile oturum kontrolü için gh auth status kullanın. Gerekirse gh auth login ile tarayıcıyı seçin. HTTPS Git kimlik doğrulaması bağımsızdır. Özel depo için macOS dakika ücretlerini kontrol edin. Deneme verilerini DeviceTest klasöründe yerel tutun.

1. GitHub'da boş, tercihen özel bir WordFlow deposu oluşturun. README eklemeyin. Actions ayarlarında GitHub tarafından sağlanan runner ve resmi eylemler açık olmalı. Özel depoda macOS dakika kotasını ve harcama sınırını kontrol edin.
2. Proje dizininde PowerShell açın. Git deposu main dalıyla başlatıldı. Aşağıdaki KULLANICI bölümünü değiştirin. Git kimliği istenirse kendi adınızı ve GitHub gizli e-posta adresinizi git config user.name ve git config user.email ile tanımlayın.

~~~powershell
git add -- App Shared Widget Tests UITests .github .gitattributes .gitignore Package.swift Probe.entitlements README.md build.sh project.yml
git commit -m "WordFlow iOS"
git remote add origin https://github.com/KULLANICI/WordFlow.git
git push -u origin main
~~~

3. Tarayıcıda GitHub oturumunu doğrulayın. Apple parolası, sertifika ve kişisel kelime verileri GitHub'a yüklenmez. Alternatif olarak GitHub Desktop ile bu klasörü mevcut depo olarak ekleyip commit ve Publish repository kullanın.
4. Actions → WordFlow iOS → son çalıştırma. Yeniden başlatmak için Run workflow seçin. Test adımı macOS'ta ortak Swift çekirdeğini sınar. XcodeGen project.yml üzerinden projeyi üretir. xcodebuild fiziksel iOS hedefini derler. Betik ana dosyayı, gömülü Cards.appex uzantısını, uzantı türünü ve ZIP bütünlüğünü kontrol eder.
5. Çalıştırma özetinde Artifacts bölümünden önce WordFlow-Basic, sonra WordFlow-Group ZIP'lerini indirin. Yalnızca dış ZIP'i açın. Basic geliştirici imzası olmadan üretilir. Group yetki isteğini yeniden imzalayıcıya iletmek için yerel codesign - imzası taşır. İkisi de doğrudan kurulamaz. Group adımı başarısız olsa bile yüklenmiş Basic çıktısını kullanabilirsiniz.
6. IPA’yı iPhone'da Safari üzerinden aynı GitHub çalıştırmasından indirip Dosyalar'da dış ZIP'e dokunarak da çıkarabilirsiniz. IPA uzantısını değiştirmeyin.

## AltStore Classic ile iPhone 15

1. [Windows kurulum kılavuzuna](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows) göre Microsoft Store üzerinden iTunes ve ardından AltServer kurun. iCloud gerekmiyor.
2. Telefonu USB ile bağlayın, kilidi açın ve bilgisayara güvenin. iTunes'da cihazın Özet ekranında Wi-Fi üzerinden eşzamanlamayı etkinleştirip uygulayın. Güvenlik duvarında AltServer'a özel ağ erişimi verin.
3. Bildirim alanındaki AltServer → Install AltStore → iPhone yolunu izleyin. Apple hesabınızı AltServer'a girin. iPhone Ayarlar → Genel → VPN ve Aygıt Yönetimi altında geliştirici hesabına güvenin. Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu'nu açın, yeniden başlatıp onaylayın.
4. AltStore Classic'te aynı hesapla giriş yapın, yerel ağ iznini verin. AltServer çalışırken USB veya aynı Wi-Fi üzerinden My Apps → + ile Dosyalar'dan Basic IPA'yı seçin. Uzantı sorulursa **Keep App Extensions** seçin. Uzantıyı kaldırmak testi geçersiz kılar.
5. [AltStore yenileme kılavuzuna](https://faq.altstore.io/altstore-classic/your-altstore) göre yedi gün dolmadan, örneğin altıncı gün AltServer açıkken My Apps → Refresh All ile AltStore ve WordFlow'u yenileyin. Kalan günleri kontrol edin. Arka planda yenileme garanti edilmez. Süre dolmuşsa AltServer'dan aynı hesapla AltStore'u yeniden kurup yenilemeyi deneyin. Uygulamayı silmek yerel verileri kaybettirebilir.

## Cihaz kabul testi

1. Basic sürümünü açın. Ana ekrana uzun basıp widget galerisinden WordFlow’u ekleyin. Küçük, orta, büyük ve kilit ekranı dikdörtgenini deneyin. Widget görünmüyorsa uzantının korunduğunu ve App ID kotasını kontrol edin. Kilit ekranında kilidi açmak gerekebilir.
2. Kart metnine dokununca Identify → Belirlemek, tespit etmek geçişini, sağ okla Occur kelimesini görün. Uygulama açılmamalı. Basic sürümünde iki ayrı depo vardır. Ana uygulamadaki değişiklikler widget’a kendiliğinden gitmez.
3. Elle deneme için widget’a uzun basın → Widget’ı Düzenle → Aktarım alanına Harbor,Liman yazın. Çoklu kart ve renkler için uygulamada Widget sekmesinde küçük bir liste seçip Aktarım kodunu kopyala seçeneğini kullanın. Kod bir içerik kopyasıdır, şifreli değildir. iOS metin alanı uzun kodları reddedebilir. Kod kullanılırken Profil alanı dikkate alınmaz. Yeni kopya eski kodla yapılan çalışmayı birleştirmez.
4. Ayarlar → Dışa aktarma ve yedekleme bölümünden tam yedek alın. Group sürümünü aynı hesapla ve uzantıyı koruyarak yükleyin. Kimlikler aynı olduğu için Basic’in yerini alabilir. Widget’ı kaldırıp yeniden ekleyin. İmzalama reddedilirse hata mesajını kaydedip Basic’e dönün.
5. Group’ta Ayarlar → Benzersiz test profili oluştur seçeneğine dokunun. Oluşan Test XXXXX adını widget düzenleyicisindeki Profil alanına aynen yazın. Aktarım boş kalsın. Grup etiketi ve Harbor kodunu kontrol edin. Kart metnine bir kez dokunun. Aynı kodla Liman görününce sağ oka bir kez basın.
6. Uygulama → Widget → oluşturduğunuz test profili → Widget sonucunu oku. İki işlem, River ve aynı kod ile yanıt işareti beklenir. Sadece dizinin bulunması yeterli değildir. Uçak modunda yeni bir test profiliyle tekrar edin.
7. Kilit ekranına uzun basıp Özelleştir → Kilit Ekranı → Widget Ekle adımlarını kullanın. Yeniden başlatıp kilidi açtıktan ve imza yeniledikten sonra son kartı ve sayacı kontrol edin.

## Kelimeler ve dosyalar

- Kelimeler → Listeleri yönet ile liste ekleyin. Adına dokunarak yeniden adlandırın. Sola kaydırarak silin. Son liste korunur. Liste silinince kelimeler Tümü bölümünde kalır.
- Artı işaretiyle kelime ekleyin. Birden çok anlam için virgül veya yeni satır kullanın. Örnekleri iki dilde aynı satır sırasıyla yazın. Kelimeye dokunarak düzenleyin. Seç ile toplu kopyalama, taşıma, favori ve silme işlemleri yapılır. Tümü görünümünde taşıma tüm eski üyelikleri kaldırır.
- Aşağı ok simgesiyle UTF-8 metni panodan veya Dosyalar’dan alın. TXT ve Anki için sekmeli metin kullanın. Anki paketleri ve medya desteklenmez. Dosyalar’ın birlikte aç menüsünde WordFlow görünürse uygulamayla açabilirsiniz. JSON bir nesne dizisi olmalı. Tam yedek ayrı ekrandan geri yüklenir.

~~~csv
english,turkish,example_en,example_tr,type,level,note
Identify,"Belirlemek, tespit etmek",We need to identify the problem.,Sorunu belirlememiz gerekiyor.,verb,B2,
Occur,Meydana gelmek,Errors may occur unexpectedly.,Hatalar beklenmedik şekilde meydana gelebilir.,verb,B1,
~~~

- Sütunları bul → başlık durumunu ve eşleştirmeyi kontrol et → Önizle. İlk iki alan zorunlu. Eşlenmeyen alanlar alınmaz. Tırnak hataları işlemi durdurur. Eksik zorunlu alan ve fazla sütun hatalarında kayıt numaralarını inceleyin. Gerekirse ayırıcıyı elle seçin.
- Listeyi ve tekrar politikasını seçin. Aynı İngilizce ifade için Atla mevcut kaydı korur. Güncelle ilk eşleşmenin anlamını ve dolu alanlarını değiştirir, hedef listeye ekler ve geçmişi korur. Yeniden ekle bağımsız kayıt açar.
- Ayarlar → Dışa aktarma ve yedekleme → Dışa aktar ile kelime verisi CSV, sekmeli TXT veya JSON biçiminde çıkar. Tam yedek tüm listeleri, zamanlamayı, ilerlemeyi, oturumu, istatistikleri ve uygulamadaki widget profillerini saklar. Basic’in ayrı widget alanı ve cihaza özgü ayarlar dahil değildir. Yedeği uygulama klasörü dışında tutun. Geri yükleme tüm kütüphaneyi değiştirir. Bir önceki kopyaya aynı ekrandan dönebilirsiniz.

## Çalışma

Ana Sayfa günlük hedef, yedi günlük grafik ve bekleyen tekrarları gösterir. Çalış sekmesinde liste, seçim, yön, sayı ve modu ayarlayın. Sınırsız seçimi tüm uygun kelimeleri bir turda kullanır. Kartı çevirmek için dokunun, ileri veya geri kaydırın. Her kart oturumda bir kez puanlanır. Kapat ile ara verin. Bitir sonucu gösterir. Yeni oturum eskisinin yerine geçer.

- Bilemedim 10 dakika, Zor en az 1 gün, Bildim en az 2 gün ve Kolay en az 4 gün sonra tekrar planlar. Aralıklar geçmiş performansla büyür. Kolay veya en az 6 gün aralığa ulaşmak öğrenildi sayılır. Yanlış cevap bu durumu sıfırlar.
- Çoktan seçmeli sorularda yeterli seçenek yoksa daha az seçenek çıkar. Yazarak çalışmada birden çok karşılık, boşluk ve harf farkı kabul edilir. Eşleştirmede önce İngilizceyi seçin. Örnek cümle çalışması iki dilde örneği olan kartları kullanır.
- Ayarlar’da İngilizce aksanı, hız ve otomatik okuma seçilebilir. Ses için cihazda ilgili sistem sesi bulunmalı. Seslendirme uygulama içindedir. Günlük yerel hatırlatma için bildirim izni verin.

## Widget profilleri

Widget → profil oluştur → liste, mod, sıra, geçiş süresi, renk, görünür kontroller → Profili kaydet. Yeni kayıtta profil sırası başa döner. Boş profil adı Ana demektir. İlerlemeyi ayırmak için farklı adlar verin. Aynı profili kullanan widget’lar aynı imleci paylaşır. Öğrenme verileri aynı depodaki kelimelere aittir.

Küçük boyutta iki ek düğme, kilit ekranında bir ek düğme kullanılır. Çevirme kart metnine dokunularak yapılır. Örnekler ve uzun modlar küçük boyutta kelime görünümüne döner. Karışık mod seçilen gösterimleri sırayla kullanır. Otomatik ilerleme 5 dakika ile 1 gün arasında planlanabilir. iOS kesin zaman garantisi vermez. Görüntüleme istatistiği oturum girişlerini ve widget geçiş işlemlerini sayar. iOS’un pasif gösterimleri kesin olarak ölçülemez.

## Güncelleme ve doğrulama

- Güncellemeden önce tam yedek alın. Aynı Apple hesabı ve paket kimlikleriyle uygulamayı silmeden güncelleyin. Silme veya farklı imzalama kapsayıcıya erişimi kaybettirebilir. Yenileme için Refresh All kullanın. İlk USB eşlemesinden sonra bilgisayar açık ve AltServer çalışırken aynı özel Wi-Fi üzerinden deneyin. Yenilemede Apple erişimi gerekir.
- App ve Widget, erişebildikleri depoda SQLite işlemleriyle güncelleme yapar. Liste sırasındaki her kelime ayrı satırda saklanır. Mevcut JSON arşivi ilk açılışta aktarılır. Eski prototipin kartları ilk açılışta alınır. Yapay kelime kotası yoktur. Büyük dosyalarda değişikliklerde sadece farklı satırlar yazılsa da kütüphane belleğe okunduğu için cihaz kaynakları belirleyicidir.
- Shared içindeki Swift testleri içe aktarma, kayıt, yedek, puanlama, sıralama ve widget işlem zincirini geçici dizinde sınar. UITests simülatörde sekmeleri, hızlı çalışma ve yeniden açılışı dener. GitHub [çıktıları](https://docs.github.com/en/actions/how-tos/writing-workflows/choosing-what-your-workflow-does/storing-and-sharing-data-from-a-workflow) süreli tutulur. Başarılı iş akışının özetinden indirin.
- Windows’ta yerel Xcode veya iOS Simulator yoktur. Bulut derlemesi ve simülatör, AltStore imzasını, WidgetKit galerisini, gerçek cihazdaki App Groups erişimini veya pil kullanımını doğrulamaz.
