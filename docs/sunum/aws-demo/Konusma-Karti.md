# 8 dakikada Sipariş Masası

**Açılış · 30 sn**

“Azure’da kurduğum sipariş uygulamasını AWS’ye taşıdım. Şimdi bir sipariş üzerinden üç şeyi göstereceğim. Uygulamayı nasıl dağıttığımı, kimin sipariş verebildiğini ve kaydı nasıl geri getirdiğimi.”

| Süre | Söyle | Ekranda işaret et |
| --- | --- | --- |
| 0:30–2:05 | EKS pod’ları yönetiyor. ECR image’ı, EBS veriyi, Secrets Manager parolayı tutuyor. | AWS eşleştirmesi ve mimari |
| 2:05–3:40 | Terragrunt mevcut Terraform birimlerini çalıştırıyor. Jenkins bu sürümü test edip AWS’ye dağıttı. | #4, `d9db2eb`, 21 test |
| 3:40–4:35 | Giriş ve sipariş verme yetkisi iki ayrı kontrol. | 401, 403, 201 |
| 4:35–5:30 | Kafka kapalıyken #2 kabul edildi. Olay DB’de bekledi ve sonra yayımlandı. | #2 kesinti deneyi |
| 5:30–7:10 | #1’in Kafka mesajını ve S3 yedeğinden dönen satırını aynı provadan gösteriyorum. | `orderId=1`, `Verified order: 1`, 11 sn |
| 7:10–8:15 | Tek worker ve broker sınırı var. Bir sonraki adım düzenli geri yükleme provası. | Sonuç ve sınırlar |

**Soru gelirse**

- **EBS / S3** EBS pod değişince aynı diski bağlar. S3 başka bir kopyadan geri dönüş sağlar.
- **Outbox** Sipariş ve olay aynı işlemde yazılır. Broker kapalıysa olay DB’de bekler.
- **11 saniye** Bu küçük lab denemesinin ölçümü.
- **S3 state / yedek** Biri AWS kaynaklarını takip eder. Diğeri sipariş verisini saklar.

**Canlı ekran takılırsa** “Aynı deneyi AWS’de kaydettim. #1’in arayüz, Kafka ve geri yükleme çıktısını açıyorum.” 9. slayda geç.

**Kapanış** “Her aşamayı somut bir çıktıyla doğruladım. Sipariş kaydı, olay mesajı ve yedekten geri gelen satır birbirini tutuyor.”
