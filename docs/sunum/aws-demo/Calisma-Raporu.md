# Bir siparişin AWS’deki yolu

**Sipariş Masası · Çalışma raporu**

Berat Doğan · Kasım 2026

> Azure’da kurduğum sipariş uygulamasını AWS’ye taşıdım. Çalıştığını göstermek için EKS’te bir sipariş oluşturdum. Aynı kaydı Kafka’da gördüm, PostgreSQL pod’unu yeniden oluşturduktan sonra okudum ve S3 yedeğinden ayrı bir veritabanına geri yükledim.

## Önce büyük resmi gör

| Ne yaptım? | Hangi sonuçla gösterdim? |
| --- | --- |
| AWS altyapısını hazırladım | Terragrunt ile mevcut S3 state kullanıldı. Son EKS planı değişiklik göstermedi. |
| Uygulamayı dağıttım | Jenkins #4 üç servisi test etti, image’ları ECR’ye gönderdi ve EKS’e dağıttı. |
| Sipariş yazmayı yetkilendirdim | Girişsiz istek 401, okuma rolündeki kullanıcı 403, yazma rolündeki kullanıcı 201 aldı. |
| Olay yayınını ve geri dönüşü denedim | #1 Kafka’da ve geri yüklenen DB’de görüldü. #2, Kafka kapalıyken kabul edildi ve sonra yayımlandı. |

## Sunuma böyle başla

“Bu projeyi tek bir sipariş üzerinden anlatacağım. Önce uygulamayı AWS’ye nasıl dağıttığımı, sonra kimin sipariş oluşturabildiğini göstereceğim. Son olarak aynı siparişi bir yedekten geri getireceğim.”

**Aklında kalması gereken üç sayı**

**#4** Jenkins çalışması · **#1** yedekten dönen sipariş · **#2** Kafka kesintisindeki sipariş.

<!-- page -->

# 1. Altyapıyı nasıl taşıdım?

Azure’daki uygulama kodu ve Helm chart’ları başlangıç noktasıydı. AWS’ye geçerken dört bağımlılığı değiştirdim.

| Azure’da | AWS’de | Projedeki iş |
| --- | --- | --- |
| AKS | EKS | Kubernetes API’si ve pod’ların yerleşimi |
| ACR | ECR | Container image’larının saklanması |
| Azure Disk | EBS | PostgreSQL ve Kafka için kalıcı disk |
| Key Vault | Secrets Manager | PostgreSQL kullanıcı adı ve parolası |

**EKS ve EC2 arasındaki fark.** EKS, Kubernetes yönetim katmanını sağlıyor. Uygulama container’ları tek EC2 worker’da çalışıyor. VPC ve subnet’ler bu kaynakların ağını belirliyor. Demo için web ve Keycloak servislerine localhost üzerinden port-forward açıyorum.

**Secret nasıl geliyor?** PostgreSQL chart’ı `postgres-credentials` adlı Kubernetes Secret bekliyor. External Secrets Operator, EKS Pod Identity ile geçici AWS kimliği alıyor. Bu kimlik Secrets Manager’daki ilgili kaydı okuyabiliyor. ESO, `username` ve `password` alanlarını Kubernetes Secret’a aktarıyor. Terraform state’inde kaydın adı ve rol tanımı var. Parola değeri Secrets Manager’a ayrı işlemle yazılıyor.

## Terraform ile Terragrunt arasındaki fark

- **Terraform** AWS kaynaklarını tanımlar, var olan altyapıyla karşılaştırır ve bir plan çıkarır. S3’teki state, tanımları AWS’deki mevcut kaynaklarla eşleştirir.
- **Terragrunt** bu projede `network`, `registry` ve `eks` dizinlerindeki Terraform’u ortak girişle çalıştırıyor. Var olan backend ve state anahtarlarını kullanıyor.
- Network ve registry planları değişiklik göstermedi. EKS değişikliği yedek kaynaklarını ekledi ve worker’ı sıfırdan bire çıkardı. Son kontrolde EKS planı da boş çıktı.

> **Sunum cümlesi** “Terraform kaynakları yönetiyor. Terragrunt ile aynı Terraform komutlarını üç altyapı biriminde, mevcut state’i koruyarak çalıştırdım.”

<!-- page -->

# 2. Commit nasıl EKS’e gidiyor?

Jenkins Mac üzerinde çalışıyor. Bu lab’da build işi Git checkout’tan başlıyor. Üç Node.js servisinin toplam 21 testi çalışıyor. Sonra Jenkins image’ları EKS worker’ın mimarisine uygun olarak derliyor. Trivy, uygulama image’larında düzeltmesi yayımlanmış yüksek ve kritik açıkları kontrol ediyor. Bu aşama başarılı olursa image’lar ECR’ye gidiyor. Helm de aynı Git SHA etiketini kullanarak EKS’e dağıtıyor.

**Gösterilecek satırlar** Jenkins #4 → `d9db2eb` → üç image digest’i → `storage: postgres` → `Finished: SUCCESS`.

İlk tarama Express bağımlılıklarında açık buldu ve çalışmayı durdurdu. Bağımlılıkları güncelledikten sonra sonuç tekrar kontrol edildi. Aynı commit’i çalıştırırsam mevcut immutable image etiketini yeniden yazmak yerine image’ı çekip tarayabiliyorum.

## Kim sipariş oluşturabilir?

Tarayıcı Keycloak ile giriş yapıyor. OpenID Connect oturum açma akışını sağlıyor. PKCE, token alma adımını giriş isteğini başlatan tarayıcıyla ilişkilendiriyor. Web App isteği arkadaki Order Service’e iletiyor. Sipariş yazılırken Order Service token’ın imzasını, kimin verdiğini, hedefini ve süresini kontrol ediyor. Ardından `order-writer` rolünü arıyor.

| Deneme | Sonuç | Nasıl anlatırım? |
| --- | --- | --- |
| Oturum açmadan yaz | 401 | Geçerli token yok. |
| Okuma rolüyle yaz | 403 | Kimlik doğrulandı. Yazma rolü yok. |
| Yazma rolüyle yaz | 201 | İstek kabul edildi ve sipariş oluşturuldu. |

Keycloak aynı PostgreSQL sunucusunda kendi DB’sini ve kullanıcısını kullanıyor. Veritabanı yeniden başladıktan sonra eski bağlantıyı kullanmaya çalışan Keycloak hata verdi. Bağlantı kontrolünü ve veritabanını da sınayan readiness ayarını ekledim. PostgreSQL’i yeniden oluşturup giriş kontrollerini bir kez daha geçtim.

<!-- page -->

# 3. Kafka durursa veriye ne olur?

User Service kullanıcıyı doğruluyor. Order Service siparişi yazarken aynı PostgreSQL transaction’ına bir **outbox** satırı da ekliyor. Transaction başarılı olunca hem sipariş hem ileride yayımlanacak olay kaydedilmiş oluyor. Order Service içindeki yayıncı bekleyen olayı alıp `orders.created` konusuna gönderiyor. Gönderimden sonra olay yayımlandı olarak işaretleniyor.

**KRaft** Kafka kümesinin metadata’sını controller’larla yönetiyor. Bu laboratuvarda bir süreç hem broker hem controller görevini üstleniyor.

**Kesinti deneyinde olanlar**

1. Kafka’yı durdurdum ve #2 siparişini oluşturdum. API `201` döndü.
2. PostgreSQL’de olay satırının yayımlanmamış olduğunu gördüm.
3. Kafka açılınca mesajı okudum. İçinde `orderId=2` vardı.

Kafka mesajı kabul ettikten sonra veritabanındaki “yayımlandı” işareti yazılamadan süreç kesilirse aynı olay tekrar gönderilebilir. Tüketici `eventId` ile tekrarları ayırt edebilir. Bu, tekrar işleme ihtimalini tasarımda hesaba katmak gerektiği anlamına geliyor.

## Disk varken neden yedek aldım?

**EBS** pod yeniden oluştuğunda aynı diski tekrar bağlamaya yarıyor. Prova sırasında PostgreSQL pod’unu yeniden oluşturup #1 siparişini okudum.

**S3 yedeği** ayrı bir kopya. Günlük çalışma için bir CronJob tanımladım. Prova işini elle tetikledim. `pg_dump` sipariş DB’sini dışa aktardı ve iş, Pod Identity ile dump’ı özel yedek alanına yazdı. Nesnede AES256 şifreleme doğrulandı. `pg_restore` ile dump’ı ayrı `demo-dr` ortamına yükledim.

> **Restore sonucu** `Restored rows: 1` · `Verified order: 1` · `Restore elapsed seconds: 11`.

Bu ölçüm indirmeyi, test DB’sini açmayı ve geri yüklemeyi kapsıyor. **RPO** kaybetmeyi göze aldığım veri aralığı, **RTO** hizmeti geri getirme hedefi. Günlük yedek planı başarılı yedeklere bağlı bir hedef verir. 11 saniye bu küçük deneyin ölçümü. Senaryo sipariş DB’siyle sınırlı.

<!-- page -->

# 4. Soru gelirse ne söylerim?

**Neden Jenkins’i cluster içine kurmadın?** Bu lab’da worker kapasitesini uygulamalara ayırmak istedim. Jenkins Mac’te çalışıyor ve Helm üzerinden EKS’e dağıtıyor. #4, yerel Git checkout ile başlatılan AWS çalışması.

**Terragrunt burada gerçekten ne yaptı?** Mevcut üç Terraform biriminin komutlarını ortak biçimde çalıştırdı. S3 backend ve state adresleri korundu. Her planın beklediğim farkı gösterdiğini kontrol edebildim.

**Kafka varsa siparişleri neden PostgreSQL’de tutuyorsun?** PostgreSQL siparişin kalıcı kaydı. Kafka siparişin oluştuğunu başka tüketicilere bildirmek için kullanılıyor. Outbox, kaydı ve gönderilecek bildirimi aynı SQL işleminde tutuyor.

**Kafka tamamen kaybolursa ne olur?** Sipariş DB’de durur. Henüz yayımlanmamış olaylar bekler. Tek broker’ın daha önce sakladığı mesajlar için ayrı kurtarma gerekir. Bir üretim kurulumunda broker çoğaltması ve tüketici tasarımını ele alırdım.

**Bir worker giderse ne olur?** Pod’lar durur. EBS diskleri bir Availability Zone’a bağlıdır. Yeni node farklı zone’da başlarsa diskli pod’lar yerleşemeyebilir. Birden çok zone’da çalışan bir üretim ortamı ve ayrı yedek stratejisi tasarlamak gerekir.

**11 saniye benim RTO’m mu?** Bu, küçük lab yedeğinin bir geri dönüş ölçümü. Üretim hedefi için daha büyük veri, altyapı açılışı, uygulamanın yeniden bağlantısı ve tekrar testleri hesaba katılır.

**En çok ne öğrendin?** “Başarıyı her adımdan önce tanımladım. Deploy için sağlık çıktısı, olay için sipariş kimliği, geri dönüş için ayrı veritabanında bulunan SQL satırı aradım.”

## Bir provada bitir

Açılışı 30 saniye sesli söyle. #4 Jenkins çıktısı, #2 kesinti testi ve #1 restore sırasını karıştırmadan ilerle. Canlı yeni sipariş açarsan, kayıtlı #1 kanıtına geçerken bunu bir cümleyle belirt.

<!-- page -->

# Kanıt dosyaları

| Konu | Bakılacak dosya |
| --- | --- |
| Jenkins ve ECR | [Jenkins çalışması](evidence/aws/jenkins-run.txt) |
| Tarayıcı girişi ve sipariş | [Keycloak ekranı](evidence/aws/01-keycloak.png) · [Sipariş ekranı](evidence/aws/02-order.png) |
| Yazma yetkisi | [401 / 403 / 201](evidence/aws/auth.txt) |
| #1 ve #2 Kafka testleri | [#1 olayı](evidence/aws/kafka.json) · [Kesinti sonucu](evidence/aws/kafka-outage.txt) |
| EBS ve geri yükleme | [Pod sonrası SQL](evidence/aws/post-restart.txt) · [S3 nesnesi](evidence/aws/backup.json) · [Restore](evidence/aws/restore.txt) |
| PostgreSQL sonrası giriş | [Keycloak tekrar denemesi](evidence/aws/keycloak-pg-recovery.txt) |

Kayıtlı sonuçlar 21 Kasım 2026 AWS provasından. #4, ana deneyler sırasında dağıtılan sürümü gösteriyor. Sonraki #5 Jenkins çalışması, arayüzdeki PostgreSQL açıklamalarını EKS’e dağıttı. Yeni tarayıcı provasında Keycloak üzerinden giriş yapıp aynı #1 kaydını açtım. Azure’daki GitOps, Istio ve gözlemleme çalışmaları önceki proje aşamasına ait.

**Ayrıntılı okumak için**

- [Kubernetes ve AWS depolama](https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html)
- [External Secrets ve Pod Identity](https://external-secrets.io/latest/provider/aws-access/#eks-pod-identity-setup)
- [Keycloak tarayıcı girişi](https://www.keycloak.org/securing-apps/javascript-adapter)
- [Kafka KRaft](https://kafka.apache.org/41/operations/kraft/)
- [PostgreSQL pg_dump](https://www.postgresql.org/docs/current/app-pgdump.html)
