# Doğrulama sonuçları

## Yerel prova

- Keycloak ve sipariş API'si. Anonim istek HTTP 401, okuma yetkili kullanıcı HTTP 403, yazma yetkili kullanıcı HTTP 201 aldı.
- Kafka mesajında `orderId=1` görüldü. Aynı sipariş, yerel dump ayrı bir PostgreSQL container'ına yüklendikten sonra `1 | Demo Coffee | 1` olarak okundu.
- Lab boyutundaki yerel dump ve geri yükleme işlemi yaklaşık 1 saniye sürdü.
- Jenkins #2 üç uygulamanın 21 Node.js testini ve Trivy ile yerel image taramalarını tamamladı.

## AWS altyapısı

- Terragrunt mevcut S3 state anahtarlarından VPC, ECR ve EKS kaynaklarını buldu. Network ve registry planları değişiklik göstermedi.
- EKS apply sonucu 7 ekleme, 1 değişiklik, 0 silme. Yedek bucket'ı ve erişim rolü eklendi, worker sayısı sıfırdan bire çıktı.
- Son EKS planı değişiklik göstermedi. EKS'in public API erişimi, bu çalışma sırasında Mac'in güncel çıkış IP'sine tek bir /32 olarak ayarlandı.

## AWS canlı prova

- Jenkins #4 başarılı. 21 test tamamlandı. Trivy, uygulama image'larında dağıtımı durduracak düzeltilebilir yüksek veya kritik bulgu bulmadı. Üç image ECR'ye aynı Git SHA ile gönderildi. Helm dağıtımı ve PostgreSQL sağlık kontrolü başarılı. [Jenkins çıktısı](aws/jenkins-run.txt)
- EKS üzerinden Keycloak girişiyle aynı yetki denemeleri tekrarlandı. Anonim istek 401, okuma yetkili hesap 403, yazma yetkili hesap 201 aldı. [Giriş ekranı](aws/01-keycloak.png) · [Sipariş ekranı](aws/02-order.png)
- Sipariş 1 Kafka'da `order.created:1` ana kimliğiyle görüldü. PostgreSQL pod'u yeniden oluşturulduktan sonra `1 | Demo Coffee` okundu. [Kafka mesajı](aws/kafka.json) · [Pod sonrası SQL çıktısı](aws/post-restart.txt)
- Kubernetes Job'u sipariş dump'ını S3'e kaydetti. Nesnenin AES256 şifrelemesi AWS'de doğrulandı. Yedeği ayrı `demo-dr` ortamında yükleyip aynı siparişi buldum. İndirme, yeni test PostgreSQL'inin açılması ve geri yüklemeyi içeren süre 11 saniyeydi. [S3 nesne bilgisi](aws/backup.json) · [Geri dönüş çıktısı](aws/restore.txt)
- Kafka kapalıyken sipariş 2 için API 201 döndü. Olay PostgreSQL'de bekledi. Broker tekrar açılınca Kafka'da `orderId=2` bulundu. [Kesinti deneyi](aws/kafka-outage.txt)
- Aynı Git SHA tekrar tarandığında üç mevcut ECR image'ı yeniden çekildi ve tarandı. Immutable etiketlere tekrar yazılmadı.
- Keycloak bağlantı kontrolü eklendikten sonra PostgreSQL pod'u tekrar oluşturuldu. Yeni oturum açma ve 401/403 kontrolleri tekrar geçti. [Bağlantı geri dönüşü](aws/keycloak-pg-recovery.txt)

## Sunumdan önce son prova

- Jenkins #5 arayüzdeki veri deposu açıklamasını güncelledi ve EKS dağıtımını tamamladı. [Son dağıtım çıktısı](aws/jenkins-rehearsal.txt)
- Güncellenmiş demo komutu iş yüklerini kontrol etti ve iki port-forward başlattı. Tarayıcıda Keycloak girişi, PostgreSQL etiketi ve geçmiş #1 kaydı doğrulandı. Bu ekranda daha önce açılan #1 ve #2 kayıtları listeleniyor. [Son prova ekranı](aws/04-order-rehearsal.png)
