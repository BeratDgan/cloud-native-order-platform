# Sipariş Masası teknik proje rehberi

Bu belge, sunumdaki kısa hikâyenin arkasındaki çalışmaları açar. Bir bölümü okurken üç şeyi takip et: hangi problemi çözdük, işi hangi bileşen yapıyor ve sonucunu nereden biliyoruz?

| Nereden başlamak istiyorsun? | Bölüm |
| --- | --- |
| Uygulama ne yapıyor, bileşenler nasıl konuşuyor? | 1 · Uygulama ve Kubernetes |
| Azure’da yazdığım CI, GitOps ve trafik ayarları | 2 · CI/CD ve trafik |
| Secret, ağ ve kabul politikaları arasındaki fark | 3 · Güvenlik |
| Bir servisin bozulduğunu nasıl anladım? | 4 · Gözlemleme ve ölçekleme |
| Azure’daki yedek ve AWS’ye geçiş | 5 · Azure dayanıklılığı, 6 · AWS altyapısı |
| Jenkins, Keycloak, Kafka ve S3 ne yapıyor? | 7–9 · AWS uygulaması ve deneyler |
| Teknik sorular ve canlı gösterim | 10 · Sorular ve kanıt dizini |

## Proje hangi aşamalardan geçti?

1. **Yerel lab.** Uygulamayı Kubernetes’te çalıştırdım. Helm ile servisleri paketledim. Calico ile ağ politikalarını, Kyverno ile kabul kurallarını ayrı deneylerde sınadım.
2. **Azure lab.** GitHub Actions, ACR ve Argo CD ile dağıtım akışını kurdum. AKS üzerinde Istio, gözlemleme, ölçekleme ve Velero ile platformu genişlettim. Azure ortamı kapatıldı. Bu bölümdeki kanıtlar önceki kurulumdan.
3. **AWS lab.** Aynı uygulamayı EKS’e taşıdım. Dağıtımı Jenkins ile yaptım. Keycloak ile sipariş yazma yetkisi, Kafka KRaft ile olay yayını ve S3 üzerinden mantıksal PostgreSQL yedeğinden dönüş ekledim.

**Okuma anahtarı.** Bir ayarın repoda bulunması, tek başına o senaryonun çalıştırıldığını göstermez. Aşağıda kurulum tanımlarıyla kayıtlı deney sonuçlarını ayrı belirttim. AWS kanıtları 21 Kasım 2026 provasına ait.

<!-- page -->

# 1 · Uygulama ve Kubernetes

Sipariş Masası küçük bir sipariş uygulaması. Üç Node.js servisi sayesinde dağıtım, yönlendirme ve arıza gibi konuları soyut bir örnek yerine gerçek bir istek üzerinden inceleyebildim.

| Parça | İşlevi | Nerede? |
| --- | --- | --- |
| Web App | Formu ve sipariş listesini sunar. Tarayıcının API isteğini Order Service’e iletir. | [web-app](../../../services/web-app/) |
| Order Service | Sipariş girdisini işler, kullanıcı bilgisine ulaşır, siparişi saklar ve listeler. AWS’de yazma yetkisini ve olay yayınını da yönetir. | [order-service](../../../services/order-service/) |
| User Service | Siparişte verilen kullanıcı kimliğine karşı gelen demo kullanıcı bilgisini döndürür. | [user-service](../../../services/user-service/) |
| PostgreSQL | Siparişleri saklar. AWS’de outbox tablosunu ve ayrı Keycloak veritabanını barındırır. | [PostgreSQL chart’ı](../../../helm/postgresql/) |

Normal bir siparişte tarayıcı Web App’e, Web App Order Service’e gider. Order Service kullanıcıyı User Service’ten kontrol eder ve kaydı PostgreSQL’e yazar. Tarayıcı doğrudan PostgreSQL’e bağlanmaz.

## Kubernetes kaynakları ne işe yarıyor?

- **Pod ve Deployment.** Pod container’ın çalıştığı birim. Deployment, uygulama pod’larının kopya sayısını ve sürüm geçişini yönetir. Web App ve Node.js servisleri bu modele uygun.
- **Service.** Pod değişse bile sabit bir ağ adı verir. Örneğin uygulama, PostgreSQL’e her seferinde değişen pod IP’si yerine servis adıyla erişebilir.
- **StatefulSet, PVC ve StorageClass.** StatefulSet PostgreSQL gibi kimliği ve diski korunması gereken bileşeni yönetir. PVC disk talebidir. StorageClass hangi sürücünün diski nasıl hazırlayacağını belirtir.
- **Helm chart ve values.** Chart, kaynakların şablonudur. Values, ortamın değerlerini verir. PostgreSQL’in Azure’da `managed-csi`, AWS’de `orders-ebs-gp3` seçmesi aynı chart’ın platforma göre ayarlanmasına bir örnek.

**Kurulumda neye bakarım?** `Running` pod durumudur. `Ready`, trafiği almaya hazır olup olmadığını söyler. `Bound`, PVC’nin bir depolama birimine eşleştiğini gösterir. Sipariş kaydını gerçekten doğrulamak için API yanıtı veya SQL satırı gerekir.

<!-- page -->

# 2 · Azure’da CI/CD, GitOps ve trafik

## GitHub Actions → ACR → Git → Argo CD

1. [GitHub Actions workflow’u](../../../.github/workflows/ci.yml) uygulama testlerini ve Helm kontrollerini çalıştırır, Docker image’larını oluşturur ve Trivy ile tarar.
2. Başarılı `main` akışı image’ı commit SHA’sıyla ACR’ye gönderir. GitHub OIDC, CI sürecinin Azure’a geçici kimlikle bağlanmasına yardım eder.
3. Git’teki Helm values dosyasında yeni image etiketi seçilir. Registry’ye push ile Git’te dağıtılacak sürümün seçilmesi iki ayrı adımdır.
4. [Argo CD Application’ları](../../../argocd/aks-applications/) Git’te seçilen durumu AKS’e uygular. Auto Sync değişikliği uygular, self-heal cluster’daki sapmayı düzeltir, prune Git’ten kaldırılan yönetilen kaynağı temizler. AppProject kapsam sınırlarını belirler.

**Gösterebileceğin kanıt.** [CI testleri](../../screenshots/02-ci-tests.png), [Trivy yüzünden duran pipeline](../../screenshots/03-trivy-scan-pipeline-broke.png) ve [Git’te replica değişikliğinin Argo CD’ye yansıması](../../screenshots/08-replica-count-increased-to-two-and-argo-get-changes-from-github-repo.png).

## Istio ve Argo Rollouts arasındaki ayrım

| Parça | Bu projede neyi kontrol ediyor? |
| --- | --- |
| Istio Gateway | Uygulamaya giren trafiğin nerede karşılanacağını. |
| VirtualService | İsteğin hangi servise veya sürüme yönlendirileceğini. Order Service için v1/v2 arasında 80/20 kuralı tanımlandı. |
| DestinationRule | v1 ve v2 gibi hedef gruplarını ve ilgili bağlantı ayarlarını. |
| Argo Rollouts | Web App’in stable ve canary sürümlerine geçiş adımlarını. |
| AnalysisTemplate | Rollout sırasında Prometheus’tan alınan Istio 5xx oranıyla geçişin ilerleyip ilerlemeyeceğini. |

Order Service v1/v2 dağılımı bir **yönlendirme deneyi**. Web App canary’si ise yeni sürümü kademeli açan bir **dağıtım akışı**. [Istio manifestleri](../../../gitops/aks-platform/) ve [Web App analiz şablonu](../../../helm/web-app/templates/analysis-template.yaml) bu ayrımı kodda gösterebileceğin yerler. Analiz sorgusunda boş metrik için sıfır yedeği olduğu için yorum yaparken test trafiği ile gerçek 5xx ölçümünü birlikte kontrol et.

<!-- page -->

# 3 · Secret, ağ ve kabul politikaları

Bu araçların her biri farklı bir soruya cevap veriyor. Birbirlerinin yerine kullanılmıyorlar.

| Soru | Bileşen | Projedeki uygulama |
| --- | --- | --- |
| Parola nerede yaşar? | Key Vault / Secrets Manager | Ortama göre PostgreSQL bilgilerinin saklandığı bulut hizmeti. Azure’da Alertmanager SMTP bilgileri için de Key Vault kullanılmıştı. |
| Pod bu bilgiyi nasıl alır? | External Secrets Operator | SecretStore bağlantıyı tarif eder. ExternalSecret hangi alanların Kubernetes Secret’a kopyalanacağını belirler. |
| ESO’nun buluta erişme hakkı nereden gelir? | AKS Workload Identity / EKS Pod Identity | Kubernetes’teki servis hesabının bulut kimliğiyle ilişkilendirilmesini sağlar. AWS rolünün izin belgesi, ilgili kaydı okumaya izin verir. |
| Hangi pod kiminle konuşabilir? | NetworkPolicy ve CNI | Azure demo ortamında varsayılan engelleme ve gerekli bağlantılar için izinler. Yerel deneyde Calico. |
| Hatalı manifest daha kurulumda nasıl yakalanır? | Kyverno | Demo workload’larında root çalıştırma kuralını kabul aşamasında denetler. |
| Servisler arası iletişim nasıl korunur? | Istio mTLS | Azure’daki `STRICT` ayarı, mesh içindeki bağlantılarda şifreleme ve karşılıklı kimlik doğrulama kullanır. |

**Kimlikleri karıştırma.** GitHub OIDC, pipeline’ın Azure’a bağlanması içindi. AKS Workload Identity, cluster içindeki ESO’nun Key Vault’a bağlanması içindi. AWS’de ise Pod Identity, örneğin ESO’ya Secrets Manager okuma, yedek işine S3 yazma ve EBS sürücüsüne disk işlemleri için farklı roller verebiliyor.

**Politika testinde ne yaptım?** Yerel ağ lab’ında önce erişimin mümkün olduğunu gördüm. Politika ile bağlantıyı kapattım, sonra yalnızca uygun pod’a izin verdim. Root pod denemesinde kabul reddini ayrı doğruladım. [Ağ kuralı sonucu](../../screenshots/16-network-policy-egress-verification.png) · [Kyverno reddi](../../screenshots/17-kyverno-admission-policy-verification.png) · [Azure Secret eşitlemesi](../../screenshots/27-secrestore-externalsecret-and-postgres-credentials-ready.png)

AWS provasının güvenlik kanıtları ESO eşitlemesi, ayrı IAM rolleri, image taraması ve Keycloak yazma yetkisi üzerine. Azure’daki mesh ve ağ politikası kanıtlarını AWS provasına ait gibi anlatma.

<!-- page -->

# 4 · Gözlemleme, alarm ve ölçekleme

Azure lab’ında amaç iki farklı soruya cevap vermekti. “Sorun var mı?” sorusunu metrikle, “Hangi istekte ne oldu?” sorusunu logla takip ettim.

| Araç | İşlevi |
| --- | --- |
| Prometheus | Sayısal metrikleri toplar. Uygulama erişilebilirliği, istek hızı ve hata oranı gibi ölçüler için sorgu çalıştırır. |
| PodMonitor | Prometheus’a hangi pod’ların, hangi port ve yol üzerinden taranacağını söyler. |
| Grafana | Prometheus panellerini gösterir. Explore üzerinden Loki’de log sorgulanabilir. |
| PrometheusRule | Target down, HTTP 5xx veya pod restart gibi alarm koşullarını tanımlar. |
| Alertmanager | Alarmı bildirime dönüştürür, uygun alıcıya yönlendirir. Azure provasındaki kanal e-postaydı. |
| Alloy ve Loki | Alloy container loglarını toplar ve Loki’ye iletir. Loki bu logları sonradan sorgulayabilmemizi sağlar. |

**Bir arıza örneği.** Grafana’da 5xx artışı gördüğünde önce etkilenen servisi belirle. Loki’de aynı zaman aralığına ve servise filtre uygula. Uygulama logundaki request ID, durum kodu ve süreyi kullanarak ilgili isteğe yaklaş. Alarm bildirimi sorunu haber verir, log ise nedenini aramaya yardım eder.

## HPA, VPA ve node kapasitesi

- **HPA**, örneğin CPU hedefi aşıldığında stateless uygulamanın replica sayısını artırır. Azure’da User Service’in ölçeklenip tekrar küçüldüğü kaydedildi.
- **VPA**, pod’un CPU ve bellek talepleri için öneri verir. Bu projede `Off` modu kullanıldı. Öneri görülebilir, değerler otomatik uygulanmaz.
- **Metrics Server**, HPA’nın kaynak kullanımını okuyabilmesini sağlar. `kubectl top` kullanım anını, pod request değerleri ise scheduler’ın yerleşim için hesaba kattığı kaynak talebini gösterir.
- **Node kapasitesi** ayrı bir sınır. HPA’nın daha çok replica istemesi yeni EC2 veya Azure VM oluşturulduğu anlamına gelmez. Tek node dolarsa ek pod bekleyebilir.

**Kanıtlar.** [Prometheus target sorgusu](../../screenshots/37-prometheus-query-for-services.png) · [Grafana paneli](../../screenshots/38-grafana-application-dashboard.png) · [Loki logları](../../screenshots/39-loki-centralized-application-logs.png) · [E-posta alarmı](../../screenshots/40-email-alertymanager-test.png) · [HPA testi](../../screenshots/42-user-service-hpa-scale-up-and-scale-down.png)

<!-- page -->

# 5 · Azure’da Terraform ve Velero

[Azure Terraform kodu](../../../terraform/) AKS, node pool, workload kimliği ve ihtiyaç duyulan erişim atamaları gibi altyapı kaynaklarını tanımlıyor. AKS’in image çekmesi için ACR izni, ESO’nun secret okuması için Key Vault izni, Velero’nun kullanacağı yedek konumu için depolama ayarları bulunuyor. Azure Storage backend, Terraform’un altyapı durumunu tutuyor.

## PostgreSQL diskini nasıl geri getirdim?

[Velero Backup tanımı](../../../ops/velero/postgresql-backup.yaml), `demo` namespace’indeki PostgreSQL etiketli kaynakları seçiyor ve disk snapshot’ı istiyor. Azure Blob Storage Velero’nun backup konumu. Disk snapshot’ı, depolama tarafında diskin bir noktadaki kopyasını temsil ediyor.

[Restore tanımı](../../../ops/velero/postgresql-restore.yaml) kaynakları ayrı bir `demo-dr` namespace’ine eşliyor. Böylece geri yükleme deneyini uygulamanın çalıştığı `demo` alanından ayırabiliyorsun. Doğrulamada PVC’nin bağlanmasına, ardından verifier pod’unun disk üzerinde `PG_VERSION` dosyasını ve PostgreSQL veri dizinini görmesine bakıldı.

**Karşılaştığım sorun.** Geri yükleme sırasında PVC bir süre `Pending` kaldı. Bu durumda yalnızca pod’a bakmak yeterli olmaz. PVC event’leri, StorageClass, bağlı PV ve pod’un yerleşimi birlikte incelenir. Son kayıtta verifier PostgreSQL dosyalarını buldu. [Yedek sonucu](../../screenshots/44-backup-sucessfull.png) · [Verifier çıktısı](../../screenshots/45-postgres-restore-verifier-ok.png)

## Yedekle ilgili üç farklı test

| Deney | Kanıtladığı şey |
| --- | --- |
| Pod silip aynı PVC ile açmak | Uygulama pod’u değişse de mevcut fiziksel diskten veri okunabiliyor. |
| Azure Velero restore | Seçili Kubernetes kaynakları ve snapshot’tan dönen disk dosyaları ayrı ortamda görülebiliyor. |
| AWS mantıksal restore | Bir PostgreSQL dump’ı ayrı veritabanına yüklenip beklenen sipariş satırı SQL ile okunabiliyor. |

Azure verifier’ın sonucu dosya varlığına dayanıyor. Belirli bir siparişi SQL ile okumak, AWS’deki ayrı mantıksal geri yükleme deneyinin sonucu.

<!-- page -->

# 6 · AWS altyapısı ve göç

AWS tarafını ağ, image deposu ve Kubernetes olmak üzere üç birimde ayırdım. Azure aşamasındaki uygulama ve Helm chart’ları kullanıldı. Altyapı sağlayıcıları değişti.

| Birim | Kaynak ve işlev |
| --- | --- |
| Network | VPC, kullanılacak alt ağlar ve internet rotası. |
| Registry | Web App, Order Service ve User Service için üç özel ECR deposu. |
| EKS | Yönetilen Kubernetes, tek EC2 worker, eklentiler ve ilgili IAM erişimleri. |
| Bootstrap | Terraform için ayrı bir S3 state alanı. |
| Yedek alanı | PostgreSQL dump’larını tutan ayrı, özel ve şifreli S3 bucket. |

**Terraform state ve Terragrunt.** Terraform, AWS’deki gerçek kaynakları state üzerinden eşleştiriyor. Terragrunt bu repoda mevcut Terraform dizinlerine ortak bir komut girişi sağlıyor. Network, registry ve EKS için mevcut S3 state anahtarları korundu. Network ve registry planları boş çıktı. AWS EKS apply sırasında yedek kaynakları eklendi ve worker sayısı sıfırdan bire çıktı. Son EKS planı değişiklik göstermedi. [AWS Terraform ve Terragrunt](../../../infra/aws/live/lab/)

## EKS’te disk nasıl oluştu?

EBS CSI sürücüsünün controller’ı AWS’de disk işlemlerini yönetiyor. Node bileşeni diski pod’un kullanacağı şekilde bağlıyor. Yetki EKS Pod Identity ile sürücünün IAM rolünden geliyor. `orders-ebs-gp3` şifreli gp3 disk tanımlar. `WaitForFirstConsumer`, disk için uygun zone’un pod yerleşimiyle birlikte belirlenmesini sağlar. Diskin zone’u ile worker’ın zone’u uyuşmazsa pod yerleşemeyebilir. [StorageClass](../../../platform/aws-demo/storageclass.yaml)

Önce geçici bir PVC ve test pod’u açtım. Diske bir cümle yazıp pod’u yeniden oluşturdum. Cümle tekrar okunabildi. Temizlikten sonra AWS, test diski için `InvalidVolume.NotFound` döndürdü. Sonra PostgreSQL ve Kafka için ayrı, `Retain` ayarlı PVC’ler kullanıldı. [Disk deneyinin adımları](../../../labs/aws-storage/README.md)

**ESO tarafı.** AWS Secrets Manager kaydı Terraform ile hazırlandı. Kullanıcı adı ve parola sonradan yazıldı. ESO’nun AWS rolü yalnızca ilgili secret’ı okuyor. [AWS SecretStore ve ExternalSecret tanımları](../../../gitops/eks-external-secrets/)

<!-- page -->

# 7 · AWS’de Jenkins ve Keycloak

## Jenkins ile bir sürümü dağıtma

Jenkins bu kurulumda Mac üzerinde çalışır. [Jenkinsfile](../../../Jenkinsfile) Git’ten commit’i alır, Node.js testlerini çalıştırır, image build ve Trivy taramasını başlatır. AWS hedefinde image’lar worker’a uygun `linux/amd64` olarak derlenir, Git SHA’sıyla ECR’ye gönderilir. Helm dağıtımı aynı etiketi kullanır ve sağlık kontrolü sipariş servisinin PostgreSQL ile hazır olduğunu doğrular.

- **#4 ana AWS provası.** Üç servis için 21 test, üç image ve başarılı dağıtım kaydedildi. [Jenkins çıktısı](evidence/aws/jenkins-run.txt)
- **#5 son prova.** Arayüzde veri deposu bilgisi düzeltildi ve tekrar dağıtıldı. EKS üzerinde Keycloak ile giriş yapıp mevcut #1 satırını PostgreSQL listesinden açtım. [Dağıtım](evidence/aws/jenkins-rehearsal.txt) · [Ekran görüntüsü](evidence/aws/04-order-rehearsal.png)

Trivy ilk denemede düzeltmesi yayımlanmış ciddi bulgular nedeniyle dağıtımı durdurdu. Express yükseltildi ve tarama tekrar geçti. ECR etiketi değiştirilemez olduğu için aynı commit’in mevcut image’ı tekrar çekilip taranabiliyor. Buradaki Jenkins denemesi yerel Git checkout ile başlatıldı ve EKS’e Helm ile dağıtıldı.

## Giriş ile sipariş yazma yetkisi

Keycloak tarayıcı kullanıcısını doğrular. OIDC giriş akışı ve PKCE sonrasında tarayıcı erişim token’ı alır. Web App token’ı Order Service’e iletir. Order Service, token’ın imzasını, veren sistemi, hedefi ve süresini kontrol eder. Sipariş oluşturma isteğinde ayrıca `order-writer` rolünü arar.

| Deneme | EKS’te sonuç |
| --- | --- |
| Geçerli oturum olmadan sipariş yaz | 401 |
| Okuma rolüyle sipariş yaz | 403 |
| Yazma rolüyle sipariş oluştur | 201 |

Keycloak, PostgreSQL’de kendi veritabanı ve kullanıcısını kullanıyor. PostgreSQL yeniden başlatılınca eski bağlantıyla giriş sırasında hata görüldü. Bağlantıyı kullanmadan önce doğrulayan ayar ve veritabanına bakan readiness kontrolü eklendi. PostgreSQL tekrar oluşturulduğunda yeni giriş de doğrulandı. [Yetki deneyleri](evidence/aws/auth.txt) · [Bağlantı geri dönüşü](evidence/aws/keycloak-pg-recovery.txt)

<!-- page -->

# 8 · Kafka KRaft ve outbox

Kafka’nın bu projedeki işi “sipariş oluştu” bilgisini taşımak. Siparişin asıl kaydı PostgreSQL’de duruyor. KRaft, Kafka kümesinin metadata’sını ve controller seçimini kendi quorum mekanizmasıyla yönetir. Lab’da tek Kafka süreci hem broker hem controller görevini üstleniyor.

## Olay ne zaman yazılıyor?

1. Order Service, sipariş kaydını ve bekleyen olay satırını **aynı PostgreSQL transaction’ında** oluşturur. Transaction başarısızsa ikisi de geri alınır.
2. Order Service içindeki arka plan yayıncısı bekleyen satırı bulur. Olayı Kafka’daki `orders.created` konusuna gönderir.
3. Kafka gönderimi onaylayınca satır yayımlandı olarak işaretlenir.

Bu yaklaşımın adı **transactional outbox**. Kafka geçici olarak erişilemiyorsa sipariş isteği tamamlanabilir. Olay veritabanında kalır ve yayıncı daha sonra tekrar dener. Kafka onayı alınır ama SQL güncellemesi tamamlanmadan süreç düşerse olay tekrar yayımlanabilir. Mesajdaki `eventId`, tüketicinin bu tekrarları ayırt etmesine yardım eder.

## İki farklı sipariş, iki farklı kanıt

| Sipariş | Deney | Sonuç |
| --- | --- | --- |
| **#1** | Normal sipariş akışı | Kafka mesajında `orderId=1` görüldü. Aynı sipariş yedekten de geri geldi. |
| **#2** | Kafka broker’ı geçici olarak kapalı | API 201 döndü. Outbox kaydı bekledi. Broker açıldığında Kafka mesajında `orderId=2` görüldü. |

**Sınır.** Tek broker yüksek erişilebilirlik sağlamıyor. S3’e alınan sipariş veritabanı yedeği, Kafka’nın broker diskini geri getirmez. Bu deneyin konusu broker kesintisinde bekleyen sipariş olayının nasıl yayımlandığı.

[KRaft manifesti](../../../platform/aws-demo/kafka.yaml) · [Yayıncı kodu](../../../services/order-service/src/order-events.js) · [#1 Kafka mesajı](evidence/aws/kafka.json) · [#2 kesinti çıktısı](evidence/aws/kafka-outage.txt)

<!-- page -->

# 9 · AWS’de yedekleme ve geri dönüş

AWS’deki amaç bir S3 nesnesinin varlığını göstermekten öteydi. İçindeki kaydın başka bir PostgreSQL ortamında okunabilir olduğunu doğruladım.

| Adım | Ne iş yapıyor? |
| --- | --- |
| CronJob | Yedek için her gün 02.00 UTC zamanını tanımlar. Kanıt olarak Job’u elle tetikledim. |
| `pg_dump` | Sipariş veritabanını PostgreSQL’in taşınabilir dump biçimine çıkarır. |
| Pod Identity ve IAM | Kubernetes yedek servis hesabını, ilgili S3 yoluna yazabilen AWS rolüyle bağlar. |
| S3 | Dump’ı özel bucket’ta saklar. Test nesnesinde AES256 şifrelemesi doğrulandı. Yedek dosyaları için 14 günlük yaşam döngüsü tanımlı. |
| `pg_restore` | Dump’ı ayrı `demo-dr` PostgreSQL ortamına yükler. Doğrulama sorgusu beklenen sipariş ID’sini arar. |

Testte PostgreSQL pod’u yeniden oluşturulduktan sonra `1 | Demo Coffee` okundu. Ardından S3’teki dump ayrı ortamda geri yüklendi. Sonuç `Restored rows: 1` ve `Verified order: 1` oldu. **11 saniye**, testte S3 indirme, geçici veritabanı açılışı ve geri yüklemeyi kapsayan ölçüm. Ayrı doğrulama ortamı test sonunda temizlendi.

## RPO ve RTO sorulursa

- **RPO** ne kadar veri kaybını göze aldığın. Günlük başarılı dump’lar arasında yaklaşık bir günlük veri aralığı olabilir. Yedek işi aksarsa, son başarılı yedeğin yaşı büyür.
- **RTO** hizmeti geri getirmek için hedeflediğin süre. 11 saniye küçük dump’ın lab ölçümü. Üretim RTO’su için boyut, altyapı kurulumu ve uygulamanın tekrar bağlanması gibi süreleri de ölçmek gerekir.

**Kapsam.** Bu test sipariş PostgreSQL veritabanına ait. Keycloak veritabanı, Kafka logları ve bütün EKS cluster’ı için ayrı kurtarma senaryoları gerekir.

[CronJob manifesti](../../../platform/aws-demo/backup.yaml) · [Geri yükleme betiği](../../../ops/aws-demo/restore.sh) · [S3 nesne bilgisi](evidence/aws/backup.json) · [SQL doğrulama sonucu](evidence/aws/restore.txt)

<!-- page -->

# 10 · Sorular, sorun giderme ve kanıt dizini

| Sorulabilecek şey | Kısa cevap |
| --- | --- |
| Neden Helm ve Terraform ayrı? | Terraform bulut kaynaklarını, Helm Kubernetes üzerindeki uygulama tanımlarını yönetiyor. |
| Jenkins ve Argo CD aynı işi mi yapıyor? | Azure’da GitHub Actions image üretip ACR’ye itti, Argo CD Git’teki sürümü AKS’e uyguladı. AWS lab’ında Jenkins image üretiminden sonra Helm dağıtımını da başlattı. |
| Docker image bir pod mu? | Image çalıştırılacak pakettir. Pod bu paketten başlayan container’ı ve çalışması için gereken ayarları taşır. |
| Keycloak ve Pod Identity aynı şey mi? | Keycloak uygulama kullanıcısını doğruluyor. Pod Identity, Kubernetes’teki bir iş yüküne AWS API’si için geçici kimlik sağlıyor. |
| EBS varken neden S3? | EBS aynı diski tekrar bağlayabilir. S3’teki bağımsız dump ayrı bir veritabanına yüklenebilir. |
| Kafka durduğunda her şey duruyor mu? | #2 deneyinde sipariş kabul edildi. Olay SQL’de bekledi ve broker geri geldiğinde taşındı. |
| Bir node kaybedilirse? | Lab tek worker’a bağlı. EBS için zone uyumu gerekir. Üretim tasarımında çoklu node, veri çoğaltma ve düzenli restore provası gerekir. |

## Sorun görürsem ilk nereye bakarım?

- **Pod Pending:** Event’ler, node kapasitesi, PVC ve zone uyumu.
- **ImagePullBackOff:** Image etiketi, registry yolu ve pull izni.
- **ExternalSecret Ready değil:** SecretStore erişimi, rol eşleştirmesi ve kaynak anahtarı.
- **Yetki sorunu:** 401 için oturum ve token, 403 için rol.
- **Olay görünmüyor:** Sipariş kaydı, outbox satırı, yayıncı logu ve Kafka konusu.
- **Restore eksik:** Yedek nesnesi, restore işinin çıktısı ve beklenen SQL satırı.

Canlı gösterim için [prova rehberi](Demo.md), sahnede kısa hatırlatma için [konuşma kartı](Konusma-Karti.pdf), kayıtların tamamı için [kanıt özeti](evidence/Sonuclar.md). Konuşmayı açarken #1 ile başla. Kafka kesintisine geçtiğinde #2’nin ayrı bir deney olduğunu söyle.
