# Sipariş Masası'nın AWS göçü

## Sunuma nasıl başlarım?

“Önceki aşamada Kubernetes ortamımı Azure'da kurdum. Bu turda aynı sipariş uygulamasını AWS'ye taşıdım. Göstereceğim akış bir siparişle başlıyor. Giriş ve yetkilendirme Keycloak ile yapılıyor, kayıt PostgreSQL'de tutuluyor, Kafka üzerinden olay yayımlanıyor ve sipariş bir yedekten ayrı bir veritabanına geri getiriliyor.”

## 1 · Altyapı ve AWS göçü

Azure'daki AKS'nin karşılığı bu lab'da EKS. EKS Kubernetes API'sini işletiyor, tek EC2 worker ise uygulama pod'larını çalıştırıyor. ACR yerine ECR image saklıyor. PostgreSQL diski EBS üzerinde ve Kubernetes onu EBS CSI sürücüsü aracılığıyla bağlıyor. Worker üzerindeki pod silinse bile disk ve PVC kaldığında yeni pod veriyi yeniden okuyabiliyor. AWS VPC ve subnet'ler bu kaynakların ağını tanımlıyor. AWS Secrets Manager kullanıcı adı ve şifreyi saklıyor. External Secrets Operator, Pod Identity üzerinden aldığı geçici izinle bu kaydı okuyor ve PostgreSQL'in beklediği Kubernetes Secret'ı üretiyor.

**Neyi gösteririm?** EKS node, EBS sürücüsü ve ESO'nun Ready durumları. Daha önce yapılan EBS deneyinde pod yeniden oluşturulduğunda eski dosya okunmuş, ardından test diski temizlenmişti.

## 2 · Terraform ve Terragrunt

Terraform, hangi AWS kaynaklarının oluşturulacağını ve mevcut kaynakların hangi durumdan hedef duruma gideceğini hesaplıyor. Terraform state kaynakların AWS kimliklerini kaydediyor ve S3'te duruyor. Terragrunt, ayrı network, registry ve EKS dizinleri için Terraform komutlarını ortak bir biçimde çalıştırıyor. Mevcut modül ve state anahtarları kullanılıyor. EKS planındaki yeni kaynaklar sipariş veritabanının S3 yedek alanı ile o alana yazan işin izinleri.

**Bana sorarlarsa** “Terragrunt burada Terraform'un yerine geçmedi. Aynı Terraform modüllerini mevcut state üzerinden ortam bazında çalıştırmak için kullanıldı. Planı denetleyerek yanlışlıkla cluster değiştirme riskini azalttım.”

## 3 · Jenkins ile CI/CD

Jenkins bu lab'da Mac üzerinde ve localhost'tan erişiliyor. Bir iş Git'ten commit'i alıyor, üç uygulamanın testlerini çalıştırıyor, container image'larını derliyor ve Trivy ile tarıyor. AWS hedefinde x86_64 image ECR'ye Git SHA etiketiyle gönderiliyor. Helm aynı etiketi EKS'te dağıtıyor. Sağlık kontrolü sipariş servisinin PostgreSQL'e bağlı olduğunu doğruluyor.

**Neden Git SHA?** Çalışan image'ı hangi kaynak kod üretti, onu bulabiliyorum. ECR etiketleri değiştirilemez. Aynı commit tekrarlanırsa var olan image yeniden taranıp kullanılıyor. İlk testte Trivy Express bağımlılıklarının güvenlik açıklarını buldu ve pipeline durdu. Express'i güncelledim, ardından testleri yeniden çalıştırdım.

## 4 · Keycloak ve sipariş yetkisi

Tarayıcı Keycloak'un giriş sayfasına yönleniyor. Başarılı girişten sonra OpenID Connect akışıyla token alıyor. PKCE, kodu başlatan tarayıcıyla token alışverişini ilişkilendiriyor. Backend imzayı, süreyi, token'ı veren realm'i, hedef uygulamayı ve `order-writer` rolünü kontrol ediyor. Bu nedenle bir hesabın giriş yapabilmesi her işlemi yapabileceği anlamına gelmiyor.

**Deneyin sonucu** Girişsiz sipariş isteği `401`, giriş yapmış okuma rolü `403`, yazma yetkili kullanıcı `201`. Kullanıcı adı ve parola sunum ekranına konmamalı. Keycloak, siparişlerin tutulduğu PostgreSQL sunucusunda ayrı bir veritabanı ve kullanıcı kullanıyor. PostgreSQL pod'u yeniden başladığında ilk denemede eski bir bağlantı giriş işlemini bozdu. Keycloak'a bağlantıyı kullanmadan önce kontrol eden ayarı ve veritabanını da doğrulayan readiness kontrolünü ekledim.

## 5 · Kafka KRaft ve PostgreSQL

Kullanıcı Servisi kullanıcı bilgisini doğruluyor. Sipariş Servisi, siparişi ve ona ait yayımlanacak olay kaydını aynı PostgreSQL işlemi içinde yazıyor. Arka plandaki yayıncı bekleyen olayı Kafka'daki `orders.created` konusuna gönderiyor. Kafka bağlantısı kesilirse sipariş ve bekleyen olay veritabanında kalıyor. Yayıncı tekrar deniyor. Kafka mesajı taşıyor, PostgreSQL siparişin asıl kaydını tutuyor.

KRaft, Kafka'nın küme bilgilerini kendi controller yapısıyla yönetiyor. Bu lab'da aynı Kafka süreci broker ve controller görevini üstleniyor. Bu düzen bir node kaybına karşı yüksek erişilebilirlik sağlamıyor. Kafka onayıyla veritabanındaki `published_at` güncellemesi arasında süreç durursa aynı `eventId` yeniden görülebilir. Tüketici olay kimliğiyle tekrarları ayırt edebilir.

## 6 · Yedekleme ve felaketten dönüş

Pod yeniden oluştuğunda EBS veriyi koruyor. Yedek, disk ya da veritabanı kaybı senaryosu için başka bir saklama alanı sağlıyor. `pg_dump` sipariş veritabanını taşınabilir bir dosyaya çıkarıyor. Kubernetes CronJob zamanlanmış kopyaları özel S3 bucket'a yazıyor. Job'un IAM rolü yalnızca kendi S3 yoluna yazabiliyor. Kayıtlar 14 gün tutuluyor. Geri dönüş denemesinde `pg_restore` ayrı bir PostgreSQL'e yazıyor ve SQL ile beklenen sipariş kimliğini arıyoruz.

**RPO ve RTO** RPO ne kadar veri kaybetmeyi göze alabileceğimizi, RTO hizmeti ne kadar sürede geri getirmeyi hedeflediğimizi anlatır. Günlük başarılı dump yaklaşık bir günlük veri kaybı penceresi bırakır. Küçük lab dump'ının ölçülen geri dönüş süresi, daha büyük üretim veritabanları için tahmin yerine geçmez. Bu senaryo sipariş veritabanı seviyesinde. Keycloak veritabanı ve Kafka logları için kurtarma senaryoları ayrı ele alınır.

## 7 · Sonuçları anlatırken

Önce geçmiş Azure çalışmasını göster. Ardından EKS, EBS ve ESO için mevcut kanıtları kullan. Canlı veya kayıtlı demoda aynı ortam içindeki sipariş kimliğini arayüz, Kafka mesajı ve geri yüklenen SQL satırı boyunca izle. Yerel ve AWS doğrulamalarının durumunu ayrı ayrı gösteren [kanıt özeti](evidence/Sonuclar.md) sunumdan önce hızlıca okunabilir.

## Teknik kaynaklar

- [EKS üzerinde EBS diskleri](https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html)
- [External Secrets Operator ve EKS Pod Identity](https://external-secrets.io/latest/provider/aws-access/#eks-pod-identity-setup)
- [Keycloak JavaScript adaptörü](https://www.keycloak.org/securing-apps/javascript-adapter)
- [Kafka KRaft](https://kafka.apache.org/41/operations/kraft/)
- [PostgreSQL pg_dump](https://www.postgresql.org/docs/current/app-pgdump.html)
