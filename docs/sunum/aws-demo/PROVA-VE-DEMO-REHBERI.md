# Sipariş Masası, EKS üzerinde: prova ve demo rehberi

Bu rehber 15–20 dakikalık teknik sunum içindir: yaklaşık 11 dakika slayt, 7 dakika canlı demo, kalan süre sorular. Slaytların konuşma notları sunumun içinde, her slaytın notlar kısmında duruyor. Bu belgede ise hazırlık, demo komutları, yedek planlar ve olası sorular var.

- Sunum: [Sipariş Masası — EKS Platformu](https://claude.ai/artifact/Mk5AaY4LSSJ4F45QGaaKeK). PPTX ve PDF bu klasörde.
- Kod: `feat/eks-platform` branch’i.

## 1. Sunumdan bir gün önce

1. Node’ları aç ve her şeyin yeşil olduğunu gör:

   ```bash
   bash ops/aws-demo/nodes.sh up
   ```

   ```bash
   bash ops/aws-demo/present.sh --check
   ```

   `--check` node’ları ve Argo CD uygulamalarının durumunu kontrol eder. Kalan Free Plan kredisini `bash ops/aws-demo/nodes.sh status` gösterir.

2. Jenkins’i aç ve bir kez başarılı build al. Docker Desktop açık olmalı.

   ```bash
   bash ops/aws-demo/jenkins.sh
   ```

   Tarayıcıda `http://127.0.0.1:8090`, kullanıcı `lab-admin`. Şifre `.git/jenkins-demo/password` dosyasında. `order-platform` job’unu iki kez çalıştır:
   - `TARGET=aws`, `SIMULATE_CANARY_FAILURE=false`: başarılı sürüm. Sonu `web-app rollout: Healthy` ve smoke test.
   - `TARGET=aws`, `SIMULATE_CANARY_FAILURE=true`: hatalı canary. Sonu `web-app rollout: Degraded` ve “Beklenen sonuç: hatalı canary analizde durduruldu”.

   Bu iki build demoda gösterilecek. Canlıda yeni build başlatmak zorunlu değil. Bu ağda bir build 10 dakikayı geçebilir; yavaşlığın çoğu image push’undan geliyor.

   Hatalı canary build’inden sonra bir başarılı build daha çalıştır. Böylece Git ve küme tekrar sağlam sürümde kalır.

3. Tam provayı (bölüm 6) bir kez baştan sona, saat tutarak yap.

4. İş bitince node’ları kapat. Kontrol düzlemi saatte $0,10 yakmaya devam eder, node’lar da kredi harcar:

   ```bash
   bash ops/aws-demo/nodes.sh down
   ```

## 2. Sunum günü, 30 dakika önce

1. `aws login --profile cloud-native-lab` ile AWS oturumunu yenile.
2. `bash ops/aws-demo/nodes.sh up`. Node’ların Ready olması 3–5 dakika sürer.
3. `bash ops/aws-demo/present.sh --check`. Kırmızı satır yoksa devam.
4. Ayrı bir terminalde port-forward’ları aç ve bu terminali kapatma:

   ```bash
   bash ops/aws-demo/present.sh
   ```

   | Adres | Ne |
   | --- | --- |
   | http://localhost:3000 | Sipariş Masası, Istio gateway üzerinden |
   | http://localhost:8081 | Keycloak |
   | http://localhost:8080 | Argo CD |
   | http://localhost:3001 | Grafana |
   | http://localhost:9090 | Prometheus |
   | http://localhost:9093 | Alertmanager |

   “Port-forward bağlantılarından biri kapandı” yazarsa pod yeniden başlamıştır. Ctrl+C ile kapat, komutu tekrar çalıştır.

5. Şifreleri **paylaşılmayan** bir terminalde al ve bir kenara yaz. Ekran paylaşımında bu terminali gösterme.

   ```bash
   kubectl --context eks-cloud-native-lab -n demo get secret orders-identity -o jsonpath='{.data.DEMO_WRITER_PASSWORD}' | base64 -d; echo
   ```

   ```bash
   kubectl --context eks-cloud-native-lab -n demo get secret orders-identity -o jsonpath='{.data.DEMO_READER_PASSWORD}' | base64 -d; echo
   ```

   Argo CD `admin` şifresi:

   ```bash
   kubectl --context eks-cloud-native-lab -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
   ```

   Grafana `admin` şifresi:

   ```bash
   kubectl --context eks-cloud-native-lab -n monitoring get secret grafana-admin -o jsonpath='{.data.admin-password}' | base64 -d; echo
   ```

6. Tarayıcı sekmelerini sırayla aç ve girişleri önceden yap: Argo CD, Sipariş Masası (çıkış yapılmış), Prometheus, Jenkins (iki build açık), AWS konsolu.
7. Ekranda iki terminal hazır olsun. Birincisi demo komutları için, büyük font. İkincisi `present.sh` için, ekranda gösterilmeyecek.

## 3. Slayt akışı ve süreler

| # | Slayt | Süre | Tek cümlelik ana fikir |
| --- | --- | --- | --- |
| 1 | Kapak | 0:30 | Azure’daki platform artık bütünüyle AWS’de ve Git’ten yönetiliyor. |
| 2 | Aynı uygulama, iki bulut | 0:45 | Önce Azure AKS, sonra AWS EKS. Bu sunum AWS halini anlatıyor. |
| 3 | Mimari: tüm sistem tek resimde | 1:30 | Haritayı dört bölge olarak göster; sonraki slaytlar buranın bir köşesi. |
| 4 | Bir siparişin yolu | 1:00 | Gateway → web-app → order-service v1/v2 → PostgreSQL + outbox → Kafka. |
| 5 | AWS’de ne var, nasıl kuruldu? | 0:45 | Altı AWS parçası, hepsi Terraform ile 4 adımda. |
| 6 | Altı parça değişti, beşi aynen geldi | 0:30 | Bulut servisleri değişti, platform araçları aynı. |
| 7 | Git ne diyorsa o çalışır | 1:00 | Argo CD Git’le kümeyi karşılaştırır; zemin → platform → uygulama. |
| 8 | Jenkins image üretir, Argo CD dağıtır | 1:00 | Jenkins kümeye dokunmuyor, Git’e yazıyor. Canary %20, 60 sn. |
| 9 | Istio trafiği bölüyor | 0:45 | 26.379 istekte tam %80/%20, sıfır hata. |
| 10 | Hatalı sürüm canary’de kalır | 0:45 | #12 Healthy, #11 Degraded: canary’de %100 5xx, sürüm durdu. |
| 11 | Altı katman | 0:45 | Her güvenlik katmanı ayrı test edildi. |
| 12 | Giriş yapmak sipariş vermeye yeter mi? | 1:00 | 401 oturum yok, 403 rol yok, 201 yazma hesabı. |
| 13 | Root pod kümeye giremez | 0:45 | Kyverno Deny ve Audit; rapor üç root container buldu. |
| 14 | Ölçekleme | 0:30 | Yükte 1’den 3 pod’a, VPA öneri veriyor. |
| 15 | Gözlem | 0:30 | Metrik, alarm ve log tek yerde. |
| 16 | Veri kaybolmadan geri dönmek | 0:45 | Yedek 23 sn, geri yükleme 19 sn, Kafka kesintisinde olay bekler. |
| 17 | Maliyet | 0:30 | Pricing Calculator 7/24: $235,61/ay, $2.827/yıl; gerçek kullanım node’lar kapatıldığı için daha düşük. |
| 18 | Demo | 7:00 | Altı kart, aşağıda. |
| 19 | Dersler | 1:00 | Yeşil ekran her şeyin çalıştığını söylemiyor. |
| 20 | Teşekkürler | — | Sorular. |

Toplam: slaytlar yaklaşık 14 dakika, demo yaklaşık 7 dakika. Süre azsa 6, 14 ve 15. slaytları birer cümleyle geç. Her slaytın ayrıntılı çalışması `SLAYT-SLAYT-CALISMA.md` içinde.

## 4. Canlı demo, adım adım

Demo slaytında altı kart var, sırası aşağıdaki adımlarla aynı.

### Adım 1 · Argo CD ve selfHeal (1 dk)

1. Argo CD’yi (http://localhost:8080) aç. 20 uygulamanın yeşil olduğunu göster. `eks-root` uygulamasına tıklayıp ağacı göster.
2. Terminalde Argo CD’nin yönettiği bir kaynağı elle sil:

   ```bash
   kubectl --context eks-cloud-native-lab -n demo delete service user-service
   ```

3. Hemen ardından:

   ```bash
   kubectl --context eks-cloud-native-lab -n demo get service user-service
   ```

   Service 1–2 saniye içinde geri gelmiştir; `AGE` sütunu birkaç saniyedir. Argo CD’de `user-service` uygulamasının geçmişinde otomatik sync görünür.

   Not: `kubectl set env` gibi Git’te hiç olmayan bir alan **eklemek** geri alınmaz. Argo CD server-side diff kullanıyor ve başka bir aracın eklediği alanı fark saymıyor. Bu yüzden demo silme ile yapılıyor.

**Söyle:** “Kümede doğruluk kaynağı Git. Argo CD’nin yönettiği bir kaynak silinir veya değiştirilirse geri getiriliyor.”

### Adım 2 · Kimlik ve yetki (1,5 dk)

1. Arayüz girişsiz açılmıyor, bu yüzden token’sız isteği terminalden göster:

   ```bash
   curl -s -w ' HTTP %{http_code}\n' -X POST http://127.0.0.1:3000/api/orders -H 'content-type: application/json' -d '{"userId":7,"product":"Demo Coffee","quantity":1}'
   ```

   Beklenen: `{"message":"Geçerli bir oturum gerekli."} HTTP 401`.
2. http://localhost:3000 aç. `demo-reader` ile giriş yap, sipariş vermeyi dene: 403. Bu kullanıcının `order-writer` rolü yok.
3. Çıkış yap, `demo-writer` ile giriş yap. Kullanıcı 7, ürün **Demo Coffee**. Sipariş ver: 201. Sipariş ID’sini yüksek sesle oku.

**Söyle:** “Token Keycloak’tan PKCE ile geliyor. order-service token’ı kendisi doğruluyor, rolü kendisi kontrol ediyor.”

### Adım 3 · Istio trafik bölmesi (1 dk)

```bash
node tests/aks/smoke.mjs http://127.0.0.1:3000
```

Çıktıda `/orders` ve `/api/orders` için v1 ve v2 sayıları görünür, yaklaşık 80/20. 100 istekte bu rastgele bir örnek, tam 80/20 çıkmaz.

İstersen Prometheus’ta (http://localhost:9090) şu sorguyu göster:

```text
sum by (destination_version) (rate(istio_requests_total{reporter="destination",destination_app="order-service"}[10m]))
```

**Söyle:** “Oran VirtualService’te. Değiştirmek için Git’te bir sayı değiştiriyorum.”

### Adım 4 · Kafka kapanınca sipariş kaybolmuyor (1,5 dk)

Kafka’yı ölçeklemek işe yaramaz: Argo CD selfHeal replica sayısını hemen geri alır. Bunun yerine pod’u siliyoruz; Kafka yaklaşık 30 saniye kapalı kalıyor. Bu 30 saniyede sipariş vermek gerekiyor, bu yüzden sipariş formunu **önce** doldur.

1. Sipariş Masası’nda formu doldur ama gönderme.
2. Terminalde:

   ```bash
   kubectl --context eks-cloud-native-lab -n demo delete pod kafka-0 --wait=false
   ```

3. Hemen siparişi gönder. 201 gelir; sipariş Kafka’ya bağlı değil.
4. Bekleyen olayı göster:

   ```bash
   kubectl --context eks-cloud-native-lab -n demo exec postgresql-0 -c postgresql -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U "${POSTGRES_USER:-postgres}" -d "${POSTGRES_DATABASE:-${POSTGRES_DB:-orders}}" -c "select order_id, published_at from order_events order by order_id desc limit 3"'
   ```

   Son siparişin `published_at` alanı boştur.
5. Kafka’nın dönmesini bekle:

   ```bash
   kubectl --context eks-cloud-native-lab -n demo wait --for=condition=Ready pod/kafka-0 --timeout=120s
   ```

6. 4. adımdaki sorguyu tekrar çalıştır. `published_at` artık dolu.

**Söyle:** “Sipariş ve olay aynı transaction’da yazılıyor. Kafka yokken olay tabloda bekliyor, Kafka dönünce yayımlanıyor. Buna transactional outbox deniyor.”

**Ters giderse:** Sipariş 30 saniyede gönderilemediyse olay zaten yayımlanmış olur. O zaman “Kafka bu kadar hızlı döndü” de ve sorguda son siparişin dolu `published_at` değerini göster. Mekanizmayı 4. slaytla anlat.

### Adım 5 · Kyverno (0,5 dk)

```bash
kubectl --context eks-cloud-native-lab apply -f tests/aks/root-pod.yaml
```

Beklenen çıktı: `admission webhook ... denied the request: Policy require-run-as-nonroot failed: Root container reddedildi`.

**Söyle:** “kyverno-demo namespace’inde kural Deny modunda. Uygulamaların olduğu demo namespace’inde ise Audit modunda; orada sadece rapor üretiyor. O rapor Kafka, Keycloak ve yedek job’unu yakaladı.”

### Adım 6 · Jenkins ve canary (1,5 dk)

1. Jenkins’te başarılı build’in konsolunu aç. Sırayla göster: testler (21/21), Trivy, ECR push, `GitOps commit: …`, `web-app rollout: Healthy`, smoke test.
2. GitHub’da `feat/eks-platform` branch’inde “Jenkins (lab)” imzalı `deploy(eks): …` commit’ini göster. Kümeye yazan Jenkins değil, Argo CD.
3. Hatalı canary build’inin konsolunu aç: `web-app rollout: Degraded` ve analiz mesajı.

**Söyle:** “Canary’ye trafiğin yüzde 20’si gidiyor. Prometheus’ta 5xx oranı yüzde 5’i geçince Argo Rollouts sürümü durduruyor; trafik eski sürümde kalıyor.”

### AWS konsolunda gösterilebilecekler

Soru gelirse veya süre kalırsa, konsolda (eu-north-1):

- **EKS → cloud-native-lab:** sürüm 1.35, node grubu `lab-1a`, add-on’lar (VPC CNI, EBS CSI, Pod Identity, metrics-server).
- **ECR:** üç depo, “Tag immutability: Enabled”, etiketler commit SHA’sı.
- **Secrets Manager:** uygulama şifreleri. Kümede bu şifrelerin kopyasını ESO tutuyor.
- **S3 → cloud-native-lab-orders-backups-…:** `orders/` altında gecelik `.dump` dosyaları.
- **Billing → Free Plan:** kalan kredi.

## 5. Bir şey ters giderse

| Belirti | Ne yap |
| --- | --- |
| `present.sh --check` node hatası verdi | `bash ops/aws-demo/nodes.sh up`, 5 dakika bekle. |
| Argo CD’de bir uygulama OutOfSync | Uygulamada **Refresh → Hard Refresh**. Geçmezse **Sync**. |
| localhost:3000 açılmıyor | `present.sh` terminaline bak. Port-forward kopmuşsa Ctrl+C, tekrar çalıştır. |
| Keycloak girişi döngüye giriyor | Tarayıcıda localhost için çerezleri sil veya gizli pencere kullan. |
| Smoke test v2 = 0 gösterdi | 100 istekte olası ama nadir. Bir kez daha çalıştır. |
| Kafka demosu zamana sığmadı | Bölüm 4, Adım 4’teki “Ters giderse”. |
| Jenkins açılmıyor | Önceden alınmış build konsollarını göster. Sorun değil: dağıtımı Argo CD yapıyor. |
| AWS oturumu düştü | `aws login --profile cloud-native-lab`. |

Genel kural: Bir adım 30 saniyeden fazla takılırsa bırak, “bunu soru kısmında tekrar deneyebiliriz” de ve sonraki adıma geç.

## 6. Prova senaryoları

### Prova A · Tam prova (25 dk)

Gerçek sunum gibi, saat tutarak. Slaytlar ve demo baştan sona. Her bölümün bitiş saatini not et. Hedef: demo slaytına 11. dakikada gelmek.

### Prova B · Sadece demo, iki kez (15 dk)

Demoyu iki kez arka arkaya yap. İkincisinde her adımda “Söyle” cümlesini yüksek sesle söyle. Kafka adımında formu önceden doldurma alışkanlığını oturt.

### Prova C · Arıza provası (10 dk)

Bilerek bir şeyi boz ve bölüm 5’teki tabloyla düzelt:

1. `present.sh` terminalini kapat, Sipariş Masası’nı yenile, hatayı gör, düzelt.
2. Argo CD’de `web-app` için **Hard Refresh** yap ve OutOfSync → Synced geçişini izle.
3. Kafka adımını formu doldurmadan dene: zaman yetmeyecek. “Ters giderse” cümlesini söyle.

### Prova D · Soru provası (10 dk)

Birinden bölüm 7’deki soruları karışık sırayla sormasını iste. Her cevap en fazla üç cümle.

## 7. Olası sorular

**Neden Jenkins, neden GitHub Actions değil?**
AWS aşamasında CI’ı kendi makinemde çalıştırmak istedim; kümeye erişim yetkisi CI’da olmasın diye. Jenkins sadece image üretiyor ve Git’e yazıyor. Kümeye yazan tek şey Argo CD.

**selfHeal her elle değişikliği geri alıyor mu?**
Argo CD’nin Git’ten yönettiği alanları ve kaynakları evet. Ama Git’te hiç olmayan bir alanı biri elle eklerse, server-side diff bunu fark saymıyor. Bunu provada `kubectl set env` ile denerken gördüm.

**Jenkins’in kümeye hiç yetkisi yok mu?**
Smoke test ve rollout durumunu okumak için kubeconfig’i var, ama dağıtım yapmıyor. Image etiketini Git’e yazıyor; kümeyi Argo CD değiştiriyor.

**Neden tek AZ?**
PostgreSQL ve Kafka’nın EBS diskleri eu-north-1a’da. EBS diski başka AZ’deki node’a bağlanamaz. Çok AZ için yönetilen veritabanı (RDS) ve MSK gerekir; Free Plan bütçesini aşıyor.

**Neden LoadBalancer yok?**
Maliyet. Demo için port-forward yeterli. Gerçek ortamda AWS Load Balancer Controller ile ALB ve bir domain eklerdim.

**VPA neden Off modunda?**
HPA CPU’ya göre pod sayısını değiştiriyor. VPA da CPU isteğini değiştirirse ikisi birbirine karşı çalışır. VPA sadece öneri veriyor; öneriyi Git’teki isteklere ben yansıtıyorum.

**mTLS STRICT neyi engelliyor?**
Sidecar’ı olmayan bir pod mesh içindeki servislere düz HTTP ile bağlanamaz. Trafik pod’lar arasında şifreli ve kimlikli.

**NetworkPolicy ile Istio aynı işi yapmıyor mu?**
Hayır, katmanları farklı. NetworkPolicy ağ katmanında, VPC CNI ile uygulanıyor ve sidecar’dan bağımsız. Istio uygulama katmanında kimlik ve şifreleme sağlıyor. Biri delinirse diğeri duruyor.

**Canary analizi neye bakıyor?**
Prometheus’taki `istio_requests_total` metriğinden sadece canary pod’larının 5xx oranına; pod adı canary’nin hash’iyle filtreleniyor. 60 saniye beklemeden sonra 15 saniyede bir, üç kez ölçüyor. Tek bir ölçüm yüzde 5’i geçerse (failureLimit 0) sürüm durduruluyor.

**Trafik yokken analiz ne yapıyor?**
İstek yoksa oran 0 çıkıyor ve hatalı sürüm de geçiyor. Jenkins bu yüzden analiz süresince gateway üzerinden sentetik istek gönderiyor.

**Bozuk sürüm ilk denemede neden geçti?**
web-app 15020 metrik portunu ilan etmiyordu, PodMonitor onu hiç toplamadı; sorgu hep 0 döndü. Port eklendi, sorgu sadece canary’ye bakacak şekilde daraltıldı. Sonra #11 Degraded, #12 Healthy oldu.

**Gizli bilgiler nerede?**
AWS Secrets Manager’da. External Secrets Operator bunları Pod Identity ile okuyup Kubernetes Secret’a yazıyor. Kümede ve repoda uzun ömürlü AWS anahtarı yok.

**Yedekten geri dönüş ne kadar sürer?**
Son provada 19 saniye: S3’ten indirme, ayrı namespace’te PostgreSQL, `pg_restore`, satır sayısı ve son sipariş ID’si kontrolü.

**Azure’daki veriyi taşıdınız mı?**
Hayır. Bu taşıma uygulamanın ve platformun AWS’de yeniden kurulmasıydı. Veri aktarımı ve trafik devri kapsam dışıydı.

**Bu kurulumun aylık maliyeti ne?**
Azure’da benzer yapı için aldığım tahmin ayda yaklaşık $219’du. AWS’de Free Plan kredisini kullanıyorum ve kullanmadığımda node’ları 0’a indiriyorum. Sabit gider EKS kontrol düzlemi: saatte $0,10.

## 8. Sunumdan sonra

```bash
bash ops/aws-demo/nodes.sh down
```

`present.sh` ve Jenkins terminallerini Ctrl+C ile kapat. `nodes.sh status` ile kalan krediyi kontrol et.
