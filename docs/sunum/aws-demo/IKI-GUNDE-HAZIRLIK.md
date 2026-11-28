# İki günde sunuma hazırlan

**Sipariş Masası · Kendi cümlelerinle anlatma rehberi**

İki günün sonunda notlara bakmadan bir siparişin yolunu çizebil, beş temel araç farkını açıklayabil ve gösterdiğin çıktının neyi kanıtladığını söyleyebil. Bu rehberi çalışma sırasında kullan. Sunum sırasında yanında yalnızca [konuşma kartı](Konusma-Karti.pdf) dursun.

## Her oturumda aynı sırayı uygula

1. **Bak.** İlgili sayfayı veya kanıtı bir kez oku.
2. **Kapat.** Ekranı kapat. Akışı çiz veya cevabı sesli ver.
3. **Karşılaştır.** Nerede takıldığını bir cümleyle yaz. Yalnızca o noktaya tekrar bak.
4. **Geri dön.** Yanlışlarını akşam ve ertesi sabah notlara bakmadan yeniden cevapla.

Bir cevabı şu sırayla kur: **İhtiyaç → bileşen → yaptığım test → sonucu.** Örneğin “Kafka durursa olay kaybolmasın istedim. Sipariş ve olay kaydını aynı SQL işlemine koydum. Broker kapalıyken #2’yi oluşturdum. Olay veritabanında bekledi ve broker geri geldiğinde Kafka’da göründü.”

## İki günün iş bölümü

| Gün | Süre | Hazır sayılmak için |
| --- | --- | --- |
| **1 · Sistemi öğren** | Üç kısa oturum, toplam 85 dk | Akışları boş kâğıda çiz ve en az bir gerçek kanıtla açıkla. |
| **2 · Sistemi anlat** | Üç kısa oturum, toplam 75 dk | Yaklaşık 8 dakikada bitir, soruları notlara bakmadan cevapla, bağlantı kesilse de devam et. |

Oturumları güne yay. Oturum sonunda bir konuda takılırsan işaretle ve sonraki turda önce ona dön.

<!-- page -->

# 1. gün · Sistemi kafanda kur

## Oturum A · Akışları çiz · 30 dk

1. **8 dk.** [Teknik rehberin](Teknik-Proje-Rehberi.pdf) 1. ve 6. bölümlerinden uygulama, Kubernetes ve AWS altyapısını oku.
2. **10 dk.** Notları kapat ve iki ayrı ok zinciri çiz. Birinde **sipariş isteği**, diğerinde **kodun dağıtımı** ilerlesin.
3. **8 dk.** “Kubernetes’te bu uygulamanın nesi değişebiliyor, nesi kalıcı?” sorusunu Pod, Service, PVC ve EBS kullanarak cevapla.
4. **4 dk.** Okların yönünü cevap anahtarıyla karşılaştır. Eksik parçaları farklı renkle yaz.

## Oturum B · İsimleri değil, görevleri öğren · 30 dk

1. **12 dk.** Teknik rehberin 2–5. bölümlerine göz gezdir. Azure döneminden her başlık için bir örnek seç: Git değişikliği, root pod reddi, 5xx alarmı, HPA veya Velero.
2. **12 dk.** Notları kapat. Şu çiftleri birer cümleyle ayır: **Terraform / Terragrunt**, **Jenkins / Argo CD**, **Keycloak / Pod Identity**, **EBS / S3 yedeği**, **HPA / VPA**.
3. **6 dk.** “Bu Azure’da mı, AWS’de mi doğrulandı?” diye her örneğin ortamını yüksek sesle söyle.

## Oturum C · Kanıtları geri çağır · 25 dk

1. **8 dk.** Teknik rehberin 7–9. bölümlerini ve [kanıt özetini](evidence/Sonuclar.md) aç. Sadece **#4**, **#1**, **#2** ve **11 sn** için birer satır not çıkar.
2. **10 dk.** Notları kapat. “Ne yaptım ve bunu nereden biliyorum?” diye kendine sor. #1 ile #2’yi ayrı anlat.
3. **7 dk.** [Jenkins çıktısını](evidence/aws/jenkins-run.txt), [Kafka mesajını](evidence/aws/kafka.json) ve [restore sonucunu](evidence/aws/restore.txt) açıp doğru satırı göster. **Akşam** bu dört işareti bir kez daha notsuz söyle.

**Gün sonu kontrolü.** Bir arkadaşına iki dakika içinde “Git’ten EKS’e, tarayıcıdan PostgreSQL’e ve S3’ten geri dönüşe” giden yolları anlatabildiğini düşün. Takıldığın tek noktayı yarın ilk iş aç.

<!-- page -->

# 2. gün · Sun ve soruları karşıla

## Oturum A · Soğuk başlangıç · 20 dk

1. **7 dk.** Notları açmadan dünkü iki zinciri çiz ve #4, #1, #2 ile 11 saniyenin ne olduğunu yaz.
2. **8 dk.** Soru sayfasından beş soru seç. Her cevaba yaklaşık 30 saniye ayır. Cevabın eksikse yanına işaret koy.
3. **5 dk.** Cevap anahtarını aç ve yalnızca işaretlediğin yerleri düzelt.

## Oturum B · Kronometreli prova · 30 dk

1. **8 dk.** [PowerPoint’i](AWS-Siparis-Masasi.pptx) baştan sona sesli anlat. Telefon ses kaydı yeterli. Sözünü unuttuğunda durup başa dönme.
2. **6 dk.** Kaydı dinle. Üç yere bak: açılışta proje ne zaman anlaşılıyor, araçların görevleri birbirinden ayrılıyor mu, hangi iddiaya hangi kanıtı gösterdin?
3. **8 dk.** İkinci provada 9. slayda gelecek kadar ilerle. Canlı bağlantı testini taklit et. “Ağ bağlantısı gecikti. AWS’de kaydettiğim #1 provasına geçiyorum” diyerek sipariş, Kafka ve restore çıktısını sırayla göster.
4. **8 dk.** Konuşma kartına en fazla üç kısa hatırlatma ekle. Cümle ezberlemek yerine sadece sırayı tut.

## Oturum C · Son kontrol · 25 dk

- **5 dk.** PDF’yi, konuşma kartını ve üç kanıtı aç. Uygulama ve Jenkins göstermesen de sunum akışını tamamlayabil.
- **10 dk.** Canlı demo yapacaksan [demo rehberini](Demo.md) kullan. Ön kontrol ve giriş ekran paylaşımından önce yapılır. Bu paketin son kontrolünde AWS oturumu süresi dolmuştu. Canlı kontrol için oturumu yeniledikten sonra `bash ops/aws-demo/present.sh --check` çalıştır.
- **10 dk.** Bir açılış ve bir kapanış provası yap. Sunumdan hemen önce yeni kurulum veya pipeline değişikliğiyle uğraşma.

**Hazır sayılma ölçütü.** İki zinciri notsuz çizebiliyorsan, iki siparişi karıştırmadan kanıtlarını gösterebiliyorsan ve prova sayfasındaki 12 sorudan en az 10’unu kendi cümlenle cevaplayabiliyorsan son provayı tamamladın. Bilmediğin noktada gözlenen sonucu ve projenin sınırını söylemen yeterli.

<!-- page -->

# Notsuz prova · 12 soru

Aşağıdaki cevapları **sesli** ver. Her birini **0** (bilmiyorum), **1** (kısmen), **2** (görev + projeden örnek) olarak işaretle. Puanı `1 / 2` gibi, ilk gün ve ikinci gün sırasıyla yaz. Son provada 2 alamadığın sorular öncelikli tekrar listen.

| # | Soru | Puan |
| --- | --- | --- |
| 1 | EKS, EC2 ve Pod’un bu projede ayrı ayrı görevi ne? | ___ |
| 2 | Git’teki bir commit EKS’te çalışan sürüme nasıl dönüşüyor? Git SHA neden önemli? | ___ |
| 3 | Azure’daki Argo CD ile AWS provasındaki Jenkins dağıtımı arasında ne fark var? | ___ |
| 4 | Terraform state ve PostgreSQL yedeği S3’te tutuluyor. İçlerinde ne var? Terragrunt nerede devreye giriyor? | ___ |
| 5 | ESO parolayı nereden alıyor? Keycloak ve Pod Identity hangi iki farklı kimliği çözüyor? | ___ |
| 6 | 401, 403 ve 201’i aldığın üç yazma denemesini anlat. | ___ |
| 7 | Sipariş ve olay neden aynı PostgreSQL transaction’ında yazılıyor? Olayı Kafka’ya kim gönderiyor? | ___ |
| 8 | #1 ile #2 hangi deneylerden? Kafka kesintisinde olayın beklediğini nerede gördün? | ___ |
| 9 | KRaft bu kurulumda neyi yönetiyor? Tek broker ve tek worker neyi sınırlar? | ___ |
| 10 | EBS, Azure Velero restore ve AWS mantıksal restore deneyleri farklı olarak neyi gösteriyor? | ___ |
| 11 | 11 saniyeye hangi adımlar dahil? RPO ve RTO neden bu süreyle tek başına belirlenemez? | ___ |
| 12 | Azure’da 5xx artarsa nereden bakarsın? HPA ve VPA neden farklı? | ___ |

**Pratik kontrol.** [9. slaytı](AWS-Siparis-Masasi.pdf#page=9) aç ve “#1 aynı sipariş” dedikten sonra üç işareti sırayla göster. Ardından [#2 kesinti kaydını](evidence/aws/kafka-outage.txt) açıp başında “Bu ayrı bir deney” de.

<!-- page -->

# Cevap anahtarı · Görev ve kanıt

1. **EKS** Kubernetes’i yönetir. **EC2 worker** pod’lara hesaplama sağlar. **Pod** container’ın çalıştığı birimdir.
2. **AWS akışı.** Git → Jenkins test/build/Trivy → ECR → Helm → EKS. SHA image’ı kaynak commit’e bağlar. #4’te 21 test ve PostgreSQL sağlık sonucu görüldü. #5 arayüz düzeltmesini tekrar dağıttı.
3. **Azure akışı.** GitHub Actions image’ı ACR’ye gönderdi. Yeni etiketi belirleyen Git değişikliğini Argo CD AKS’e uyguladı. AWS deneyinde Jenkins, ECR push sonrasında Helm dağıtımını da başlattı.
4. **State**, Terraform’un AWS kaynaklarını eşleştirmesi için. **Dump**, PostgreSQL verisini ayrı bir veritabanına geri getirmek için. Terragrunt repo içindeki üç Terraform birimiyle aynı state anahtarları üzerinden çalıştı.
5. **ESO**, AWS tarafında Secrets Manager değerlerini Kubernetes Secret’a eşitler. **Pod Identity**, pod’a AWS API’si için geçici kimlik sağlar. **Keycloak**, uygulamaya giriş yapan tarayıcı kullanıcısını doğrular.
6. **401** geçerli token yok. **403** kimlik var, sipariş yazma rolü yok. **201** rolü olan kullanıcı siparişi oluşturdu.
7. **Outbox** sipariş ve bekleyen olay kaydını tek SQL işleminde tutar. Order Service içindeki yayıncı Kafka’ya yollar. Olayın tekrar gönderilmesi mümkün, tüketici `eventId` ile ayırt edebilir.
8. **#1** normal akışın Kafka ve S3 restore kanıtı. **#2** broker kapalıyken kabul edilen sipariş. Olayın yayımlanmadığı önce PostgreSQL’de, broker dönünce olayın ulaştığı Kafka’da görüldü.
9. **KRaft**, Kafka kümesinin metadata’sını controller’larla yönetir. Lab’da bir süreç broker ve controller. Tek broker veya worker kaybı hizmeti kesebilir. EBS’nin erişilebilir olduğu zone da önemlidir.
10. **EBS** aynı diskte pod sonrası kalıcılık. **Velero** ayrı namespace’e dönen snapshot dosyaları. **AWS dump restore** ayrı PostgreSQL’de `Verified order: 1`. Bunlar farklı kontrol seviyeleri.
11. **11 saniye**, S3 indirme, test DB açılışı ve restore ölçümü. **RPO** kabul edilebilir veri kaybı penceresi. **RTO** hizmeti geri getirme hedefi. Üretim hedefi için daha geniş ölçüm gerekir.
12. **5xx** için Grafana/Prometheus ile zaman ve servisi belirle, Loki’de o aralığın loguna bak. **HPA** replica sayısını değiştirir. **VPA** bu lab’da sadece pod başına kaynak önerir.

<!-- page -->

# Sunum günü · Son 10 dakika

## Açık tutacağın üç şey

1. **[Sunum](AWS-Siparis-Masasi.pptx)** · 1. slaytta başla. Soru gelirse mimari için 3, kanıtlar için 9, sınırlar için 10’a dön.
2. **[Konuşma kartı](Konusma-Karti.pdf)** · Ezber unuttuğunda sırayı görmek için.
3. **[Kanıt dizini](evidence/Sonuclar.md)** · #4 dağıtım, #1 normal sipariş ve geri dönüş, #2 kesinti testi.

## Anlatırken takılırsan

- **Kavramı açıklamak için** “Bu parça burada şu işi yapıyor…” deyip bir projedeki örneğe dön.
- **Soru uzun gelirse** “Doğru anladıysam, node kaybında verinin ne olacağını soruyorsunuz” gibi bir cümleyle konuyu netleştir.
- **Sınır sorulursa** “Bu deneyde ayrı PostgreSQL’e sipariş verisini yükledim. Keycloak ve Kafka için aynı restore senaryosu uygulanmadı.”
- **Ekran açılmazsa** 9. slayda geç. 90 saniye terminalle uğraşmak yerine kayıtlı sipariş zincirini göster.
- **Canlı sipariş açarsan** yeni ID’yi oku. Kayıtlı #1’e geçtiğini açıkça söyle.

## Kapatmadan önce

Projenin şu cümlesini kendi kelimelerinle söyle: “AWS’ye taşıdığım uygulamanın dağıtımını Jenkins ile, yazma yetkisini Keycloak ile, kesintide veri davranışını Kafka ve PostgreSQL ile, geri dönüşü de S3 yedeğiyle test ettim.” Sonra dosyaları hazır bırak. Son dakikada açıklayacağın sırayı bir kez daha hatırla.
