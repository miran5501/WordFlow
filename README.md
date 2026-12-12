# WordFlow · iOS 17+ teknik prototipi

Windows üzerinde kaynaklar hazırlandı. İlk sürümün Swift testleri ve IPA derlemeleri geçti. İmzalama ve iPhone testi bekliyor. Bu sürümün amacı kişisel hesapla çalışan bir kurulum ve veri yolu seçmek. Gerçek kelime arşivinizi henüz yüklemeyin.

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
git add -- App Shared Widget Tests .github .gitattributes .gitignore Package.swift Probe.entitlements README.md build.sh project.yml
git commit -m "WordFlow iOS prototipi"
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

1. Basic'i açın. Ana ekrana uzun basıp widget galerisinden WordFlow'u ekleyin. Küçük, orta, büyük ve kilit ekranında dikdörtgen aileyi deneyin. Görünmüyorsa uygulamayı bir kez çalıştırın, uzantının tutulduğunu ve App ID kotasını kontrol edin. Gerekirse telefonu yeniden başlatın.
2. Kartta Identify → Çevir → Belirlemek, tespit etmek → sağ ok → Occur beklenir. Uygulama açılmamalı. Uygulamayı kapatıp tekrarlayın. Ayrı depolar durumunda uygulamadaki düzenleme widget'a kendiliğinden gitmez.
3. Uygulamada aşağıdaki iki satırı kaydedin. İlk kartı kopyalayın. Ana ekranda widget'a uzun basın → Widget'ı Düzenle → Kart alanına yapıştırın. Çevir ile Türkçe karşılığını kontrol edin. Bu yalnızca manuel aktarım testidir.

~~~csv
Harbor72,Liman72
River73,Nehir73
~~~

4. Group IPA'yı aynı hesapla ve uzantıyı koruyarak kurun. Paket kimlikleri aynıdır, önceki sürümün yerini alabilir. Widget'ı kaldırıp yeniden ekleyin, Kart alanı boş kalsın. İmzalama reddedilirse hatayı kaydedin ve Basic'e dönün.
5. Uygulama grup dizini bulduysa “Benzersiz test destesi hazırla” düğmesini kullanıp onaylayın. İlerleme adı ve Kart boş, otomatik geçiş kapalı olsun. Widget'ta Grup etiketi ve yeni ilk kelime görünmeli. Çevir ve sonraki düğmelerine birer kez basın. Uygulamaya dönüp Widget sonucunu oku seçin. Aynı kodla River, işlem sayısı 2 ve widget yanıtı alındı mesajı görünmeli. Sadece grup dizininin bulunması veya örnek kartın görünmesi yeterli kanıt değildir.
6. Uçak modunda yeniden deneyin. Telefonu yeniden başlatıp kilidi açtıktan ve AltStore imzasını yeniledikten sonra verinin kaldığını kontrol edin. Sonuçları iOS ve AltStore sürümü, paket adı, galeri, çevirme, ileri ve geri aktarım olarak kaydedin. Hesap bilgilerinizi paylaşmayın.

## Kapsam ve kararlar

Uygulama destenin, uzantı ilerleme dosyasının tek yazarıdır. Yerel JSON dosyaları atomik yazılır. Yeni UUID eski sayacı geçersiz kılar. Grup adı için yalnızca bu projeye ait adaylar denenir. Profilde metin araması bir uyumluluk denemesidir, yetki sağlamaz. Cihaz testinde İlerleme adı boş ve otomatik ilerleme kapalı kalsın. Uygulama yalnızca bu varsayılan sayacı okur. Ayrı ilerleme için widget ayarlarında farklı adlar verin. Aynı ayarlardaki widget’lar aynı sayacı kullanır. Otomatik modda 30 dakikalık geçişler planlanır, dokununca süre yeniden başlar. Tek kartta zamanlama çalışmaz.

Başlıksız giriş iki sütun ister. Virgüllü karşılıkları çift tırnağa alın. Ek sütunlar ancak english,turkish ile başlayan uygun genişlikte bir başlık varsa atlanır. Onaylı değişiklik bir önceki desteyi yedekler. Geri yükleme kartları getirir ve ilerlemeyi sıfırlar. XCTest tırnak, BOM, Türkçe karakter, ayraç, geçersiz kayıt ve döngüsel seçim davranışını kapsar.

Cihaz doğrulamasına kadar kapsam bu deneyle sınırlı. Sonraki aşamalar liste ve dosya yönetimi, bağımsız widget ayarları ve otomatik sıralama, ardından tam ekran çalışma, testler, tekrar ve istatistikler. Bunlar bu sürümde bulunmuyor.

## Güncelleme ve veri koruma

1. Prototipte yalnızca deneme verisi kullanın. Değiştirmeden önce metin alanındaki tüm metni kopyalayıp Dosyalar’da bir UTF-8 metin dosyasına veya Notlar’a kaydedin. Geri almak için yapıştırıp kaydı onaylayın. Bu işlem sayacı sıfırlar. Tek yerel yedek sadece bir önceki desteyi tutar.
2. Mevcut sürüm işlem sayacının taşınabilir yedeğini sunmaz. Test kaydına sayaç ile son kartı elle yazın. Tam çalışma geçmişi ve yedekleme sonraki aşamadadır. Uygulamayı silmek yerel veriyi kaybettirebilir.
3. Güncellemede aynı Apple hesabı, aynı paket türü ve kimliklerle, uygulamayı silmeden yeni IPA’yı AltStore üzerinden yükleyin. İmzalama değişirse eski kapsayıcıya erişim garanti değildir. Basic ve Group depoları ayrıdır. Yenileme için yeniden yükleme yerine Refresh All kullanın.
4. İlk USB eşlemesinden sonra kabloyu çıkarın. Özel Wi-Fi ağında AltServer çalışan bilgisayarı açık tutun. iPhone’da Refresh All ile iki uygulamanın süresini kontrol edin. Bulunmazsa USB ile yeniden deneyin. Uygulamanın çalışması çevrimdışı, ücretsiz imza yenilemesi ise Apple erişimi gerektirir.
5. Kilit ekranına uzun basın, Özelleştir → Kilit Ekranı → Widget Ekle üzerinden WordFlow dikdörtgenini seçin. Kilitliyken kimlik doğrulama istenebilir. Hassas içerik kullanmayın.

## Test kapsamı

Swift Package Manager geçici bir dizinde üretimdeki JSON okuma ve yazma kodunu sınar. Test, widget ile aynı süreçte bir işlem dizisini canlandırır. iOS imzalama ve iki ayrı süreç arasındaki erişimi kanıtlamaz. GitHub [çıktı sistemi](https://docs.github.com/en/actions/how-tos/writing-workflows/choosing-what-your-workflow-does/storing-and-sharing-data-from-a-workflow) IPA dosyalarını süreli saklar. Süre dolarsa iş akışını yeniden çalıştırın. GitHub oturumunuzla indirin. Her iki paketi de aynı anda yüklemeyin.
