# Sunum provası

## Sunumdan önce

1. [Konuşma kartını](Konusma-Karti.pdf) aç. PowerPoint ve PDF kopyasını yanında tut.
2. Proje kökünde salt okunur ön kontrolü çalıştır. Worker, secret ve tüm demo iş yükleri hazırsa komut başarılı döner.

   ```bash
   bash ops/aws-demo/present.sh --check
   ```

3. Canlı gösterim için hazırlık ekran paylaşımından önce yapılır. Gerekirse `aws login --profile cloud-native-lab` ile oturumu yenile. `bash ops/aws-demo/present.sh` iki port-forward’ı açar ve adresler yanıt verdiğinde “Demo hazır” yazar. Şifreyi ayrı, paylaşılmayan terminalde al.

   ```bash
   kubectl --context eks-cloud-native-lab -n demo get secret orders-identity -o jsonpath='{.data.DEMO_WRITER_PASSWORD}' | base64 -d; printf '\n'
   ```

## Sunum sırasında

1. [Sipariş Masası](http://localhost:3000) üzerinde `demo-writer` ile giriş yap. Kullanıcı 7 ve **Demo Coffee** ile yeni sipariş oluştur. ID’yi oku.
2. “Şimdi kayıtlı #1 provasına dönüyorum” de. 9. slaytta #1’i tekrar izle. [Kafka mesajı](evidence/aws/kafka.json) ve [restore çıktısı](evidence/aws/restore.txt) aynı siparişe ait.
3. Jenkins açıksa [#4 çalışmasını](http://127.0.0.1:8090/job/order-platform/4/) açabilirsin. [Jenkins ekran görüntüsü](evidence/aws/03-jenkins.png) ve [konsol özeti](evidence/aws/jenkins-run.txt) çevrimdışı olarak da var. Yedek geri yükleme adımlarını sunum sırasında tekrar çalıştırman gerekmez.

## Bir şey aksarsa

| Durum | Yapılacak |
| --- | --- |
| AWS oturumu dolmuş | Sunum öncesi oturumu yenile. Süre kısıtlıysa slayt 9’a geç. |
| AWS oturumu açık, EKS API erişilemiyor | Cluster erişimi belirli bir çıkış IP’sine bağlı. IP değişikliğini sunum öncesi çöz, sunumda kayıtlı kanıtı aç. |
| Uygulama Pending | Node’un zone’u ile PostgreSQL/Kafka disklerinin zone’u farklı olabilir. Mevcut kanıtı aç. |
| 3000 veya 8081 dolu | Önceki port-forward ya da yerel Compose’u kapat. Ardından başlatıcıyı yeniden çalıştır. |
| Jenkins arayüzü açılmıyor | #4 ekran görüntüsü veya konsol özetini kullan. Jenkins bu lab’da Mac’te çalışıyor. |

Ctrl+C iki port-forward’ı kapatır. Worker ve EKS AWS’de çalışmaya devam eder. EBS disklerinin bağlı olduğu zone nedeniyle canlı sunumdan hemen önce worker’ı sıfırlama.
