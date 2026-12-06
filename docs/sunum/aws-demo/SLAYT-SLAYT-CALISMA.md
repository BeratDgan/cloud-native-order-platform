# Slayt slayt çalışma rehberi

Her slayt için aynı düzen var:

- **Ekranda ne var:** slaytta ne gördüğün.
- **Söyle:** yüksek sesle prova edeceğin konuşma.
- **Bilmen gerekenler:** konuşmanın arkasındaki gerçek bilgi.
- **Olası sorular:** gelebilecek sorular ve kısa cevapları.
- **Zayıf nokta:** takılabileceğin yer ve ona hazır cevabın.
- **Koda bak:** sunumdan önce bir kez aç ve oku.

Bunu bitirince sıradaki iki belge:

- `PROJE-OGRENME-REHBERI.md`: konuları derinlemesine anlatır.
- `PROVA-VE-DEMO-REHBERI.md`: canlı demonun komutlarını içerir.

Deste: https://claude.ai/artifact/Mk5AaY4LSSJ4F45QGaaKeK

**Çalışma yöntemi:**

1. Her slaytta önce "Söyle" kısmını sesli oku.
2. Sonra "Olası sorular" kısmını kapat ve cevapları kendin söyle.
3. Takıldığın soruyu işaretle, "Koda bak" kısmındaki dosyayı aç.

Son bölümdeki kontrol listesindeki her maddeyi rahatça söyleyebiliyorsan hazırsın.

---

## Akış

Sunum dört bölümden oluşur. Ana fikir: önce haritayı göster, sonra haritanın her köşesini büyüt. 2. slayttaki mimari resim bu yüzden en önemli slayt. Sonraki slaytların üst satırında “haritada: …” yazar; o slaytı anlatırken bu satırdan resme geri bağla.

| # | Slayt | Bölüm |
| --- | --- | --- |
| 1 | Kapak | Bağlam |
| 2 | Yolculuk: Aynı uygulama, iki bulut | Bağlam |
| 3 | **Mimari: tüm sistem tek resimde** | Bağlam |
| 4 | Bir siparişin yolu | Bağlam |
| 5 | AWS’de ne var, nasıl kuruldu? | Platform |
| 6 | Taşıma: altı parça değişti, beşi aynen geldi | Platform |
| 7 | GitOps: Git ne diyorsa o çalışır | Platform |
| 8 | Jenkins image üretir, Argo CD dağıtır | Platform |
| 9 | Istio trafiği bölüyor | Platform |
| 10 | Hatalı sürüm canary’de kalır | Platform |
| 11 | Güvenlik: altı katman | Güvence |
| 12 | Giriş yapmak sipariş vermeye yeter mi? (401/403/201) | Güvence |
| 13 | Kyverno: root pod kümeye giremez | Güvence |
| 14 | Ölçekleme | Güvence |
| 15 | Gözlem | Güvence |
| 16 | Arıza ve dönüş | Güvence |
| 17 | Maliyet: 7/24 açık kalsa ne tutar? | İşletme |
| 18 | Demo | İşletme |
| 19 | Dersler | İşletme |
| 20 | Teşekkürler | İşletme |

**Süre:** slaytlar yaklaşık 14 dakika, demo yaklaşık 7 dakika. Süre azalırsa 6, 14 ve 15. slaytları birer cümleyle geç.

---

## 1 · Kapak

**Ekranda ne var:** başlık, “Azure’da kurduğum platformun tamamı artık AWS’de”, altta 20/20 Argo CD uygulaması Synced · Healthy.

**Söyle:** “Bu sunum bir taşımanın son hali. Önce Azure’da AKS üzerinde bir platform kurdum, sonra hepsini AWS’ye, EKS’e taşıdım. Kümeye elle bir şey uygulamıyorum; her şey Git’ten geliyor. Alttaki satır şu anki gerçek durum: 20 uygulamanın hepsi senkron ve sağlıklı.”

**Bilmen gerekenler:**

- 20 = 1 kök uygulama (eks-root) + 19 alt uygulama.
- *Synced*: kümedeki hal Git’teki halle aynı.
- *Healthy*: kaynaklar çalışıyor (pod’lar hazır, Deployment’lar tamam).

**Olası sorular:**

- *Synced ile Healthy farkı ne?* Synced, Git ve kümenin aynı olduğunu söyler. Healthy, kaynağın çalıştığını söyler. Synced olup Healthy olmayan bir uygulama olabilir; örneğin image çekilemiyorsa.

**Zayıf nokta:** Sunum öncesi node’lar kapalıysa bu satır yalan olur. `nodes.sh up` ve `present.sh --check` çalıştır.

---

## 2 · Yolculuk

**Ekranda ne var:**

- Sol: Azure AKS dönemi (Ağustos–Eylül).
- Sağ: AWS EKS dönemi (Kasım–Aralık).
- Alt: 153 commit.

**Söyle:** “Projeyi Ağustos sonunda Azure’da başlattım. GitOps, service mesh, policy ve gözlem araçlarını AKS üzerinde kurdum. Kasımda AWS’ye geçtim. Altyapıyı Terraform ile baştan kurdum. Uygulamaya Keycloak ile giriş ve Kafka ile sipariş olaylarını ekledim. Azure’daki platform araçlarının hepsini EKS’e taşıdım.”

**Bilmen gerekenler:**

- Azure tarafında CI GitHub Actions’tı, AWS tarafında Jenkins.
- Keycloak ve Kafka sadece AWS tarafında var.

**Olası sorular:**

- *Neden AWS’ye geçtin?* → **Burayı sen doldur.** Gerçek sebebini bir cümleyle söyle: maliyet, iş ilanları, öğrenme hedefi ya da kredi. Uydurma.
- *Azure ortamı hâlâ duruyor mu?* Kod repoda duruyor (`values-aks.yaml`, `gitops/aks-*`). Küme kapalı.

**Zayıf nokta:** “Senin katkın ne?” sorusu. Cevabın hazır olsun. Mimari kararlar, Terraform, Helm values, Argo CD yapısı, canary analizi, policy’ler ve hata ayıklamalar senin. Hangi kısmı araçla hızlandırdıysan dürüstçe söyle.

---

## 3 · Mimari (en önemli slayt)

**Ekranda ne var:** draw.io mimari resmi ve sağda “nasıl okunur” dört maddesi.

**Söyle (90 saniye, soldan sağa):**

1. “Bu, sunumun haritası. Sonraki her slayt bu resmin bir köşesini büyütüyor.”
2. “Sol üst benim Mac’im. Tarayıcıdan uygulamaya giriyorum, Terraform ile AWS’yi kuruyorum, Jenkins de image üretiyor.”
3. “Sol alt GitHub. Kümede ne çalışacağı burada yazılı.”
4. “Ortadaki büyük kutu EKS kümesi. demo namespace’i asıl uygulama: web-app, order-service’in v1 ve v2’si, user-service, PostgreSQL, Kafka ve Keycloak. istio-system trafiği yönetiyor, monitoring izliyor, argocd de Git’i kümeye uyguluyor.”
5. “Sağda AWS’nin kendi servisleri: S3’te Terraform kaydı ve yedekler, Secrets Manager’da veritabanı şifresi, ECR’de image’lar.”
6. “Düz oklar kullanıcının isteği, kesikli oklar teslimat.”

**Bilmen gerekenler (resimdeki her kutu):**

| Kutu | Ne iş yapar |
| --- | --- |
| Tarayıcı :3000 | port-forward ile web-app’e gelir. Load balancer yok. |
| ingressgateway | Istio’nun giriş kapısı. ClusterIP tipinde, dışarı açık değil. |
| istiod | Istio’nun beyni. Sidecar’ları ayarlar, mTLS sertifikalarını dağıtır. |
| web-app | Arayüz ve `/api` proxy’si. Argo Rollouts canary’si. |
| order-service v1/v2 | Sipariş API’si. Trafik %80/%20 bölünür. |
| user-service | “Bu kullanıcı var mı?” sorusuna cevap verir. |
| Keycloak | Giriş ve token. Realm adı `orders`. |
| PostgreSQL | `orders` ve `order_events` tabloları. EBS gp3 diskte. |
| Kafka | `orders.created` topic’i. KRaft modunda, tek broker. |
| orders-backup | Her gece 02:00 UTC’de `pg_dump` alır ve S3’e yazar. |
| Prometheus / Grafana / Alertmanager / Loki ← Alloy | Metrik, pano, alarm, log. |
| Argo CD | eks-root + 19 uygulama. |
| kontrolcüler | kyverno, argo-rollouts, vpa, external-secrets ve EKS eklentileri: metrics-server, ebs-csi, vpc-cni, pod-identity. |

**Olası sorular:**

- *Neden load balancer yok?* Saatlik ücretli, kredi sınırlı. Gerçek ortamda ALB ve bir domain eklerim.
- *Node’lar neden public subnet’te?* NAT gateway de ücretli. Node’lar public subnet’te. Kubernetes API sadece benim /32 IP’ime açık (`public_access_cidrs`). Dışarıya servis açmadım; LoadBalancer veya NodePort yok.
- *Pod Identity nedir?* Bir pod’un ServiceAccount’una AWS IAM rolü bağlar. Kümede statik IAM anahtarı tutmaya gerek kalmaz. ESO ve yedek job’u bununla S3 ve Secrets Manager’a erişiyor.

**Zayıf nokta:** Resim kalabalık. Hepsini okuma; dört bölgeyi göster ve bir isteğin yolunu parmakla takip et.

**Koda bak:** `docs/diagrams/eks-mimari.drawio`

---

## 4 · Bir siparişin yolu

**Ekranda ne var:** Tarayıcı → Gateway → web-app → order-service → user-service, aşağıda PostgreSQL ve Kafka.

**Söyle:** “Kullanıcı Keycloak’tan token alıyor. İstek Istio gateway’den web-app’e, oradan order-service’e gidiyor. Trafiğin yüzde 80’i v1’e, 20’si v2’ye. order-service önce user-service’e kullanıcıyı soruyor. Sonra siparişi ve olay kaydını aynı transaction’da PostgreSQL’e yazıyor. Arka plandaki yayıncı bu olayları Kafka’ya basıyor. Kafka çökse bile sipariş kaybolmuyor.”

**Bilmen gerekenler (Transactional Outbox):**

1. `orders` tablosuna sipariş, `order_events` tablosuna olay yazılır. İkisi aynı SQL transaction’ında olduğu için ya ikisi birden yazılır ya hiçbiri.
2. API bu noktada `201` döner. Kafka’ya henüz gidilmedi.
3. Yayıncı her 2 saniyede `published_at IS NULL` olan olayları alır, bir turda en fazla 10 tane. Kafka’ya gönderir ve `published_at` alanını doldurur. Sorguda `FOR UPDATE SKIP LOCKED` var, yani iki pod aynı olayı aynı anda almaz.
4. eventId biçimi `order.created:<id>`. Teslim garantisi *at-least-once*, yani en az bir kez: Kafka’ya gönderim ile tablo güncellemesi arasında hata olursa aynı olay tekrar gidebilir. Tüketici eventId ile tekrarı ayıklar.

**Olası sorular:**

- *Neden direkt Kafka’ya yazmıyorsun?* Veritabanına yazıp Kafka’ya yazamazsam olay kaybolur. Önce Kafka’ya yazıp veritabanına yazamazsam, olmayan bir siparişin olayı gider. Outbox ikisini tek transaction’a bağlıyor.
- *Kafka’yı kim tüketiyor?* Bu lab’de ayrı bir tüketici servisi yok. Mesajı Kafka’dan okuyarak doğruladım.
- *Exactly-once neden değil?* Dağıtık sistemde pahalı. At-least-once ile tüketicide idempotency daha pratik.

**Koda bak:**

- `services/order-service/src/postgres-order-repository.js` (`create`, `publishNextOrder`)
- `services/order-service/src/order-events.js`

---

## 5 · AWS’de ne var, nasıl kuruldu?

**Ekranda ne var:** üstte altı kart (Ağ, Küme, Image deposu, Disk, Şifre kasası, Yedek). Altta “Hepsi Terraform” ve 4 adım.

**Söyle:** “Üstte AWS’de ne kurduğum, altta nasıl kurduğum. Hiçbirini konsoldan tıklamadım, hepsi Terraform kodu. Dört parça sırayla kuruluyor. İlki Terraform’un kendi kayıt defteri. Terraform neyi kurduğunu bir state dosyasında hatırlıyor, o dosyayı S3’te tutuyorum. Sonra ağ, sonra image deposu, en son küme.”

**Bilmen gerekenler:**

- **State:** Terraform’un “neyi kurdum” listesi. Kaybolursa Terraform kaynakları tanımaz. S3’te tutulur, `use_lockfile` ile iki kişi aynı anda değiştiremez.
- **Bootstrap:** bu ilk parçanın adı, yani state bucket’ını kuran adım. Tavuk-yumurta problemi: state’i saklayacak bucket’ı da bir şeyin kurması gerekiyor.
- **Terragrunt:** dört Terraform parçasını birbirine bağlar. Örneğin eks parçası network parçasının çıktısını (subnet ID’leri) okur.
- **Ağ:** VPC `10.40.0.0/16`, subnet’ler `10.40.0.0/24` (1a) ve `10.40.1.0/24` (1b).
- **Neden tek AZ:** EBS diski sadece kendi AZ’sindeki node’a takılabilir. PostgreSQL ve Kafka diskleri 1a’da, node’lar da 1a’da.
- **ECR:** etiketler *immutable*: aynı etiket ikinci kez push edilemez. 3 depo var: web-app, order-service, user-service.
- **EKS eklentileri:** pod-identity-agent, ebs-csi, vpc-cni (NetworkPolicy açık), metrics-server.
- **Ölçek ayarı:** node grubunun `desired_size` değerinde `ignore_changes` var. `nodes.sh` node sayısını değiştirince Terraform bunu geri almaya çalışmaz.

**Olası sorular:**

- *Neden dört ayrı state?* Küme değişikliği ağı riske atmasın, hata olursa etki alanı küçük kalsın.
- *Terraform ile Terragrunt farkı?* Terraform kaynakları kurar. Terragrunt birden çok Terraform parçasını, ortak ayarlarını ve sıralarını yönetir.
- *Multi-AZ yapsan ne değişir?* Veritabanını RDS’e, Kafka’yı MSK’ya alırım. Disk AZ’ye bağlı olmaz. Bütçeyi aşar.

**Koda bak:** `infra/aws/` (bootstrap, `live/lab/network`, `live/lab/registry`, `live/lab/eks`, `modules/`).

---

## 6 · Taşıma: altı değişti, beşi aynı

**Ekranda ne var:** Azure ile AWS karşılaştırma tablosu.

**Söyle:** “Buluta bağlı parçalar değişti: küme, registry, CI, şifre kasası, disk ve yedek. Kubernetes üstünde koşan platform araçları aynen geldi. Helm chart’larını yeniden yazmadım; values-aks.yaml ve values-eks.yaml yan yana duruyor.”

**Olası sorular:**

- *Neden Velero değil de pg_dump?* Korunması gereken tek veri PostgreSQL. Mantıksal yedek ucuz ve doğrulaması kolay. Velero tüm kaynakları ve diskleri yedekler; burada gereksiz.
- *Neden GitHub Actions yerine Jenkins?* → **Burayı sen doldur.** Gerçek sebebini söyle; örneğin Jenkins’i öğrenmek veya yerelde çalışması.

---

## 7 · GitOps

**Ekranda ne var:** GitHub → Argo CD → EKS akışı, “fark varsa düzeltir” oku, altta 3 adım (zemin, platform, uygulamalar).

**Söyle:** “Kümenin nasıl olması gerektiği Git’te yazılı. Argo CD kümenin şu anki halini Git’le sürekli karşılaştırıyor. Git değişirse uyguluyor. Biri kümede elle bir şey silerse onu da geri getiriyor, buna selfHeal deniyor. Kurulumu tek tek yapmadım: kümeye tek bir kök uygulama verdim, o 19 uygulamayı sırayla açtı. Önce zemin, sonra platform araçları, en son uygulamalar.”

**Bilmen gerekenler:**

- **App-of-apps:** `eks-root`, `argocd/eks/apps` klasöründeki Application tanımlarını oluşturur.
- **Sync wave sırası** (küçük sayı önce kurulur):

| Wave | Ne kurulur |
| --- | --- |
| −40 | namespaces |
| −30, −29, −28 | istio-base, istiod, gateway |
| −25 | kyverno, monitoring, vpa |
| −24 | argo-rollouts |
| −20 | loki, alloy |
| −15 | eks-secrets (ESO) |
| −10 | eks-platform, eks-policies, eks-observability |
| −5 | eks-runtime |
| 0 | postgresql |
| 1 | user-service, order-service |
| 2 | web-app |

- **prune:** Git’ten silinen kaynak kümeden de silinir.
- **selfHeal:** kümede elle yapılan değişiklik geri alınır.
- **ignoreDifferences:** Rollout replica sayısı (HPA değiştiriyor) ve VirtualService web-app ağırlıkları (Argo Rollouts değiştiriyor) Argo CD tarafından düzeltilmez. Yoksa iki kontrolcü birbirini ezer.
- **Argo CD ve ESO** ilk kurulumda bir kez Helm ile kurulur. Argo CD kendini kuramaz.

**Olası sorular:**

- *Argo CD neden kendi kendini kurmuyor?* İlk kurulumda kümede Argo CD yok. Bir kez Helm ile kurulur, sonrası Git’ten yönetilir.
- *`kubectl set env` yapsam geri alınır mı?* Server-side diff kullanıldığı için bazı alan değişiklikleri fark sayılmayabilir. Silinen bir Service ise 1–2 saniyede geri gelir. Demoda silme gösteriliyor, bu yüzden.
- *Push mu pull mu?* Pull. Argo CD küme içinden Git’i okur. Jenkins’in kümeye erişim yetkisi yok.

**Koda bak:** `argocd/eks/` klasörü, bir Application dosyasındaki `argocd.argoproj.io/sync-wave` anotasyonu.

---

## 8 · Teslimat hattı

**Ekranda ne var:**

- Üst satır, Jenkins: test → build → Trivy → ECR → Git commit.
- Alt satır, EKS: Argo CD → canary → analiz → %50 ve %100 → smoke.

**Söyle:** “Jenkins kümeye dağıtım yapmıyor, sadece Git’e yazıyor. Test, build, Trivy taraması ve ECR’ye push. Sonra values-eks.yaml’daki image etiketini commit edip push ediyor. Argo CD değişikliği görüp uyguluyor. web-app canary ile çıkıyor: önce trafiğin yüzde 20’si, 60 saniye bekleme, sonra hata oranı ölçülüyor. Temizse yüzde 50, sonra 100. En sonda smoke test.”

**Bilmen gerekenler:**

- Image etiketi commit SHA’sıdır. ECR immutable olduğu için aynı etiket ezilemez; hangi kodun çalıştığı her zaman bellidir.
- Trivy, `--ignore-unfixed` ile HIGH ve CRITICAL açık bulursa build’i durdurur. Henüz yaması olmayan açıklar build’i durdurmaz.
- Build `linux/amd64` için yapılıyor: Mac ARM, node’lar x86.
- Release betiği `ops/aws-demo/gitops-release.sh`.

**Olası sorular:**

- *Jenkins neden kubectl apply yapmıyor?* CI’ya küme yetkisi vermek riskli, Git geçmişi de kaybolur. GitOps’ta tek doğru kaynak Git.
- *Geri almak nasıl?* Git’te önceki etiketi geri commit ederim (git revert). Argo CD eski sürümü uygular.
- *Jenkins nerede çalışıyor?* Mac’te, port 8090. Lab için; gerçek ortamda kümede veya yönetilen CI’da olur.

**Koda bak:** `Jenkinsfile`, `ops/aws-demo/gitops-release.sh`

---

## 9 · Istio trafik bölme

**Ekranda ne var:** %80,0 ve %20,0, altında 26.379 istek, 0 hata, 175,7 istek/sn.

**Söyle:** “VirtualService’te order-service için ağırlıklar 80 ve 20. 150 saniye boyunca 40 eşzamanlı istemciyle 26.379 istek gönderdim. 21.101’i v1’e, 5.278’i v2’ye gitti; oran tam 80’e 20. Hiç hata yok. Mesh içinde mTLS STRICT: sidecar’ı olmayan bir pod düz HTTP ile bağlanamıyor.”

**Bilmen gerekenler:**

- **VirtualService:** “trafik nereye gitsin” kuralı.
- **DestinationRule:** v1/v2 alt kümeleri ve `ISTIO_MUTUAL` TLS.
- **PeerAuthentication STRICT:** sadece mTLS kabul edilir.
- **Native sidecar:** Istio sidecar’ı Kubernetes init container’ı olarak başlar. Uygulamadan önce hazır olur, Job’lar da düzgün biter.
- Yük testi: `tests/aks/load.mjs`.

**Olası sorular:**

- *mTLS ne sağlıyor?* Pod’lar arası trafik şifreli ve iki taraf da sertifikayla kimliğini kanıtlıyor.
- *Oranı nasıl değiştirirsin?* Git’teki ağırlığı değiştiririm, Argo CD uygular.
- *v1 ile v2 farkı ne?* Aynı servisin iki sürümü. Yanıttaki `servedBy` alanı hangisinin cevap verdiğini gösterir.

---

## 10 · Canary

**Ekranda ne var:**

- Jenkins #12: Healthy, ölçümler 0/0/0, 2 dk 43 sn.
- Jenkins #11: durduruldu.
- Terminalde: `Metric "istio-5xx-rate" assessed Failed due to failed (1) > failureLimit (0)`.

**Söyle:** “Aynı Jenkins job’ını bir parametreyle bilerek bozuk sürüm üretecek şekilde çalıştırdım. Prometheus’ta sadece canary pod’larının hata oranı ölçülüyor. İlk ölçümde yüzde 100 hata görüldü ve Argo Rollouts sürümü durdurdu. Kullanıcıların en fazla yüzde 20’si, en fazla bir dakika etkilendi.”

**Bilmen gerekenler:**

- Adımlar: setWeight 20 → pause 60s → analiz → setWeight 50 → pause 30s → 100.
- Analiz:
  - 15 saniye arayla 3 ölçüm.
  - Eşik 0,05 (%5).
  - failureLimit 0: tek kötü ölçüm sürümü durdurur.
  - Sorgu canary pod-template-hash’ine göre süzülür, yani sadece yeni sürüme bakılır.
- “failed (1) > failureLimit (0)”: bir başarısız ölçüm, izin verilen sıfırı aştı.

**Olası sorular:**

- *Durunca trafik ne oluyor?* Ağırlık sıfıra döner, trafiğin tamamı stable sürüme gider.
- *Neden sadece canary pod’larına bakıyorsun?* Tüm trafiğe baksam %20’lik bozukluk ortalamada seyrelir, eşiği geçmeyebilir.
- *İlk denemede neden geçti?* (19. slayt) web-app metrik portunu ilan etmiyordu, Prometheus hiç toplamadı, analiz hep 0 gördü.

**Koda bak:** `helm/web-app/templates/analysis-template.yaml` ve aynı klasördeki `deployment.yaml`.

---

## 11 · Güvenlik: altı katman

**Ekranda ne var:** kimlik, ağ, mesh, admission, gizli bilgi, tedarik zinciri.

**Söyle:** “Her katmanı ayrı test ettim. Kimlik ile Kyverno’yu sonraki iki slaytta açıyorum. Burada diğer dördü: NetworkPolicy ile order-service’e sadece web-app ve gateway ulaşabiliyor. mTLS ile pod’lar arası trafik şifreli. Şifreler Secrets Manager’da, kümeye ESO ile geliyor. Trivy açık bulursa build duruyor.”

**Bilmen gerekenler:**

- **NetworkPolicy:** demo namespace’inde *default-deny*. Her izin tek tek yazılı. VPC CNI uyguluyor; eklentide NetworkPolicy seçeneği açık.
- **ESO akışı (şifre kümeye nasıl geliyor):**
  1. Şifre Secrets Manager’da durur: `cloud-native-lab/postgresql`.
  2. ESO’nun ServiceAccount’una Pod Identity ile bir IAM rolü bağlı.
  3. SecretStore, “AWS Secrets Manager, eu-north-1” bilgisini tanımlar.
  4. ExternalSecret, “şu kaydı al, `postgres-credentials` Secret’ına yaz” der.
  5. PostgreSQL ve order-service bu Secret’ı ortam değişkeni olarak okur.
  6. ESO kaydı saatte bir yeniler.

**Olası sorular:**

- *Kubernetes Secret zaten base64, güvenli mi?* base64 şifreleme değil. EKS’te etcd şifreleniyor. Asıl kazanç, şifrenin Git’te olmaması ve tek yerde döndürülebilmesi.
- *NetworkPolicy testini nasıl yaptın?* Yetkisiz pod’dan istek zaman aşımına düştü, web-app’ten geçti. Smoke test bu yüzden web-app pod’undan yapılıyor.

---

## 12 · Kimlik: 401, 403, 201

**Ekranda ne var:** üç sütun. Her birinde istek, yanıt durumu, başlık ve gövde.

**Söyle:**

- “Birincisi oturum yok. Authorization başlığı yok. Servis 401 dönüyor ve WWW-Authenticate: Bearer başlığıyla ‘bana Bearer token getir’ diyor.”
- “İkincisi okuma hesabı. Token geçerli ama order-writer rolü yok, bu yüzden 403: seni tanıyorum ama yetkin yok.”
- “Üçüncüsü yazma hesabı. Rol var, sipariş yazılıyor, 201 Created ve Location başlığı yeni siparişin adresini veriyor.”

**Bilmen gerekenler:**

- **OIDC:** OAuth 2.0 üstüne kimlik katmanı. Keycloak kimlik sağlayıcı.
- **PKCE (S256):** tarayıcıdaki uygulama client secret saklayamaz. Her girişte rastgele bir doğrulayıcı üretilir, özeti gönderilir. Token alınırken asıl değer gösterilir, araya giren biri kodu kullanamaz.
- **JWT kontrolleri** (`order-auth.js`):
  - İmza RS256, Keycloak’un JWKS adresinden alınan açık anahtarla doğrulanır.
  - `iss` beklenen issuer olmalı.
  - `aud` = `orders-api` olmalı.
  - `exp` ve `sub` alanları olmalı.
  - `realm_access.roles` içinde `order-writer` olmalı.
- Token yoksa veya doğrulanamıyorsa (süresi dolmuş, imza bozuk) yanıt 401. Token geçerli ama rol yoksa 403.
- Kullanıcılar `demo-writer` (rol var) ve `demo-reader` (rol yok).

**Olası sorular:**

- *401 ile 403 farkı?* 401: kimliğini kanıtlamadın. 403: kimliğin belli, bu işe yetkin yok.
- *Süresi dolmuş token ne döner?* 401. Doğrulama hatası 401’e düşer.
- *Kontrol neden gateway’de değil, serviste?* Bu lab’de rol kontrolü uygulama mantığı. Istio’da RequestAuthentication ve AuthorizationPolicy ile gateway’e de taşınabilir; sonraki adım.
- *Audience neden önemli?* Başka bir servis için verilmiş token bu API’de kullanılamasın.

**Canlıda dene:**

```bash
curl -s -w ' HTTP %{http_code}\n' -X POST http://127.0.0.1:3000/api/orders \
  -H 'content-type: application/json' -d '{"userId":7,"product":"Demo Coffee","quantity":1}'
```

**Koda bak:** `services/order-service/src/order-auth.js` (25 satır, ezberle).

---

## 13 · Kyverno

**Ekranda ne var:** gerçek ret mesajı ve üç kart (Deny, Audit, raporun bulduğu).

**Söyle:** “Kyverno kümenin kapı görevlisi. Pod oluşturulmak istenince API isteği Kyverno’ya soruyor, kural tutmazsa pod hiç oluşmuyor. Kural: her container runAsNonRoot true olmalı ve kullanıcı ID’si 0 olmamalı. Aynı kural iki modda çalışıyor. kyverno-demo’da Deny, bu mesaj orada çıkıyor. Uygulamaların olduğu demo’da Audit, sadece rapor yazıyor. O rapor Kafka, Keycloak ve yedek job’unun root çalıştığını buldu, üçünü de düzelttim.”

**Bilmen gerekenler:**

- **Admission webhook:** API sunucusu kaynağı kaydetmeden önce dış bir servise sorar.
- **NamespacedValidatingPolicy:** Kyverno 1.20’nin yeni CEL tabanlı politika türü. Kural bir CEL ifadesi.
- Kural `containers`, `initContainers` ve `ephemeralContainers` alanlarının hepsine bakar. Container’da değer yoksa pod seviyesindeki `securityContext` değerine düşer.
- Audit modunda `istio-init` hariç tutulur: sidecar trafiğini yönlendirmek için NET_ADMIN ile root çalışmak zorunda.
- **Neden root kötü?** Container’dan kaçış açığında root, node üzerinde daha fazla yetki demek.

**Olası sorular:**

- *Neden önce Audit?* Çalışan sistemi bozmadan neyin kırılacağını görmek için. Rapor temizlenince Deny’a geçilir.
- *Pod Security Admission ile farkı?* PSA hazır profiller sunar (restricted vb.). Kyverno özel kural yazmaya, rapor almaya ve mutate etmeye izin verir.
- *Raporu nasıl görüyorsun?* `kubectl get policyreport -n demo`

**Koda bak:** `gitops/eks-kyverno/require-run-as-nonroot.yaml`, `tests/aks/root-pod.yaml`

---

## 14 · Ölçekleme

**Ekranda ne var:** HPA tablosu (dört servis 1 → 3) ve VPA önerileri.

**Söyle:** “Yük testinde dört servis de 42 saniye içinde 1’den 3 pod’a çıktı. order-service-v1 trafiğin yüzde 80’ini aldığı için ilk o ölçeklendi. VPA’yı bilerek sadece öneri modunda çalıştırıyorum, HPA ile kavga etmesinler diye.”

**Bilmen gerekenler:**

- HPA hedefi %60 CPU, 1–3 pod. CPU yüzdesi pod’un *request* değerine göre hesaplanır; request 50m.
- metrics-server HPA’ya CPU verisini sağlar (EKS eklentisi).
- VPA önerileri: v1 93m, v2 78m, web-app 78m, user-service 49m, bellek 100Mi.
- **Neden ikisi birlikte sorun?** VPA CPU request’ini değiştirirse HPA’nın yüzde hesabı kayar, iki kontrolcü birbirine tepki verir.

**Olası sorular:**

- *Node yetmezse?* Cluster Autoscaler veya Karpenter gerekir. Bu lab’de yok, node sayısı sabit 2.
- *VPA önerisini nasıl kullanırsın?* Request değerlerini Git’te güncellerim.

---

## 15 · Gözlem

**Ekranda ne var:** Prometheus, 3 alarm, Alloy → Loki ve LogQL sorgusu.

**Söyle:** “Uygulama metrikleri Istio sidecar’ının 15020 portundan toplanıyor, uygulamaya ayrı port açmadım. Üç alarm kuralı var, hepsi Git’te. Loglar için her node’da Alloy çalışıyor ve Loki’ye yolluyor. Alttaki sorgu son 5 dakikada hangi servisten kaç satır log geldiğini gösteriyor.”

**Bilmen gerekenler:**

- Prometheus: 30 saniyede bir toplar, 24 saat saklar, 5Gi disk.
- **enablePrometheusMerge:** sidecar, uygulamanın ve kendi metriklerini 15020’de birleştirir. PodMonitor bunu toplar.
- Alarmlar:
  - ApplicationTargetDown
  - HighHttp5xxRate (%5 üstü)
  - DemoPodRestarted
  - İlk ikisi 2 dakika sürerse tetiklenir.
- Loki: SingleBinary modu, 72 saat saklama, 3Gi disk. Alloy DaemonSet olarak her node’da bir tane çalışır.
- Sorgu sonucu: order-service 281, user-service 145, web-app 108, kafka 3.

**Olası sorular:**

- *Alarm nereye gidiyor?* Alertmanager’a. Bu lab’de bir alıcı (Slack, e-posta) bağlı değil; sonraki adım.
- *Trace var mı?* Yok. Sonraki adım Tempo veya Jaeger.

---

## 16 · Arıza ve dönüş

**Ekranda ne var:** 23 sn yedek, 19 sn geri yükleme ve Kafka kesintisinin 3 adımı.

**Söyle:** “Yedek her gece alınıp S3’e yazılıyor. Elle tetiklediğim yedek 23 saniye sürdü. restore.sh en son yedeği ayrı bir namespace’e yükleyip satır sayısını ve son sipariş ID’sini karşılaştırıyor: 19 saniye, 6 siparişin 6’sı geldi. Kafka kapanınca sipariş yine alınıyor, olay tabloda bekliyor, Kafka dönünce yayımlanıyor.”

**Bilmen gerekenler:**

- CronJob 02:00 UTC’de çalışır. `pg_dump -Fc` sıkıştırılmış özel biçimde yedek alır. S3’te AES256 ile şifrelenir, 14 gün sonra silinir. S3’e erişim Pod Identity ile.
- Geri yükleme `demo-dr` namespace’ine yapılır, canlı veritabanına dokunulmaz.
- **Kafka demosu:** `kafka-0` pod’u silinir, yaklaşık 30 saniye kapalı kalır. Replica sayısını sıfıra çekmek işe yaramaz, Argo CD selfHeal hemen geri alır.

**Olası sorular:**

- *RPO / RTO ne?* RPO en fazla 24 saat (gece yedeği). RTO lab’de dakikalar mertebesinde (19 sn geri yükleme + uygulama ayarı).
- *Kafka ve Keycloak yedekleniyor mu?* Hayır. Bu prova sipariş veritabanını kapsıyor; diğerleri ayrı iş.
- *Yedeği hiç denemezsen?* Denenmemiş yedek yedek sayılmaz. Bu yüzden restore.sh doğrulama yapıyor.

**Koda bak:** `ops/aws-demo/restore.sh`, `platform/aws-demo/backup.yaml`

---

## 17 · Maliyet

**Ekranda ne var:**

- Solda AWS Pricing Calculator’ın 7/24 tahmini: **$235,61 / ay**, **$2.827,32 / yıl**.
- Sağda kalem kalem çubuklar: EC2 $153,58, EKS $73,00, Public IPv4 $7,30, EBS $1,00, S3 + ECR + Secrets Manager $0,73.

**Söyle:** “Bu, kurulumun birebir aynısının Pricing Calculator’daki 7/24 açık tahmini: ayda 235, yılda yaklaşık 2.827 dolar. Paranın üçte ikisi iki EC2 sunucusu, üçte biri EKS kontrol düzlemi. Load balancer ve NAT koymadım, o kalemler yok. Gerçek harcamam bunun altında, çünkü çalışmadığım zaman node’ları kapatıyorum.”

**Bilmen gerekenler:**

- Hesap linki: https://calculator.aws/#/estimate?id=fd4a06bb3693d9c55e2218e1b5e41e9d60edf756
- Hesaba giren kalemler:
  - EKS: 1 küme.
  - EC2: 2 × m7i-flex.large, On-Demand, %100 kullanım, node başına 30 GB gp3 disk.
  - EBS: 4 × 3 GB gp3.
  - Public IPv4: 2 adres.
  - S3: 1 GB. ECR: 3 GB. Secrets Manager: 1 secret.
- Kontrol düzlemi saatte $0,10; günde $2,40, ayda $73. Node’lar kapalıyken de ödenir.
- Ölçülen gerçek kullanım: node açık günde ≈ $5,07, kapalı ≈ $2,55. Kalan kredi $94,19 (5 Aralık).
- Cost Explorer’da krediler maliyeti sıfır gösterir. Brüt maliyeti görmek için Charge type → Excludes → sadece Credit.

**Olası sorular:**

- *AWS, Azure’dan pahalı mı?* Azure tahmini ayda $218,95’ti ve tek node içindi. AKS’in kontrol düzlemi ücretsiz katmanda bedava, EKS’inki ayda $73. Fark buradan geliyor.
- *Nasıl ucuzlatırsın?*
  - Savings Plan veya Spot instance kullanırım.
  - Gece ve hafta sonu node’ları otomatik kapatırım.
  - Graviton (ARM) instance’a geçerim. Bunun için image’ları arm64 için de build etmek gerekir.
- *Production’da ne tutar?* Çok AZ, RDS, MSK, ALB ve NAT eklenir; birkaç kat artar. Kalemleri say, rakam uydurma.

---

## 18 · Demo

**Ekranda ne var:** büyük “Demo” yazısı ve altı kart. Süre yazmıyor.

**Sıra ve tek cümleler:**

1. **GitOps:** user-service Service’ini sil. “Argo CD 1–2 saniyede geri getirdi.”
2. **Yetki:** oturumsuz, sonra demo-reader, sonra demo-writer. “401, 403, 201.”
3. **Trafik:** smoke test, Prometheus’ta v1/v2. “Oran 80’e 20.”
4. **Kafka:** formu önceden doldur, `kafka-0` pod’unu sil, hemen gönder. “Sipariş alındı, olay Kafka dönünce gitti.”
5. **Kyverno:** `kubectl apply -f tests/aks/root-pod.yaml`. “Pod hiç oluşmadı.”
6. **Canary:** Jenkins’te #12 ve #11 konsolları. “Biri geçti, biri durdu.”

Komutların tamamı ve “ters giderse” planları `PROVA-VE-DEMO-REHBERI.md` 4. bölümde.

---

## 19 · Dersler

**Söyle:** “Ortak nokta şu: bir aracın ‘Healthy’ demesi işin yapıldığı anlamına gelmiyor. Her bileşeni çıktısıyla test ettim: Loki’ye sorgu attım, canary’ye bozuk sürüm gönderdim, policy’ye root pod verdim.”

**Dört hikâye, birer cümle:**

- **Loki:** chart’ta olmayan bir mod seçilmişti, sadece Service oluştu. Argo CD yeşildi, log yoktu.
- **Canary:** metrik toplanmıyordu, analiz hep 0 gördü, bozuk sürüm geçti.
- **NetworkPolicy:** smoke testi yanlış pod’dan yapıyordum, policy kesti. Test gerçek istemciden, web-app’ten yapılıyor.
- **Kyverno:** Audit raporu benim kaçırdığım üç root container’ı buldu.

**Olası soru:** *Bir daha yapsan neyi farklı yaparsın?* Her bileşen için “çalıştığını nasıl kanıtlarım?” testini kurulumla birlikte yazarım.

---

## 20 · Teşekkürler ve “büyütsem” soruları

Sıradaki adımlar sorulursa:

| Konu | Şu an | Büyütsem |
| --- | --- | --- |
| Erişim | port-forward | ALB + domain + TLS sertifikası |
| Dayanıklılık | tek AZ, tek broker | çok AZ, RDS, MSK |
| Ölçek | sabit 2 node | Karpenter |
| İzleme | outbox bekleme süresi ölçülmüyor | en eski bekleyen olayın yaşı için metrik ve alarm |
| Alarm | alıcı yok | Slack veya e-posta |
| Yedek | sadece PostgreSQL | Kafka ve Keycloak için de geri yükleme testi |
| Yetki | serviste | Istio AuthorizationPolicy ile gateway’de de |

Bunların çoğu Free Plan bütçesini aşıyor; bilinçli olarak dışarıda bıraktım.

---

## Son kontrol listesi

Her maddeyi kâğıda bakmadan söyleyebiliyorsan hazırsın:

- [ ] Mimari resmi 90 saniyede, dört bölge olarak anlatabiliyorum.
- [ ] Bir siparişin yolunu ve outbox’ın neden gerektiğini anlatabiliyorum.
- [ ] State ve bootstrap nedir, neden tek AZ, bunları söyleyebiliyorum.
- [ ] GitOps’u “Git olması gereken, küme olan, Argo CD karşılaştırır” diye anlatabiliyorum.
- [ ] Sync wave sırasını kabaca söyleyebiliyorum: zemin → platform → uygulama.
- [ ] Jenkins’in neden kümeye dokunmadığını söyleyebiliyorum.
- [ ] Canary adımlarını ve analizin neden sadece canary pod’larına baktığını söyleyebiliyorum.
- [ ] 401 ile 403 farkını ve JWT’de nelerin kontrol edildiğini söyleyebiliyorum.
- [ ] Kyverno Deny ile Audit farkını ve neyi yakaladığını söyleyebiliyorum.
- [ ] ESO ile şifrenin kümeye nasıl geldiğini 5 adımda söyleyebiliyorum.
- [ ] HPA ile VPA neden birlikte CPU’ya karar vermez, söyleyebiliyorum.
- [ ] Yedek ve geri yükleme sürelerini, RPO’yu söyleyebiliyorum.
- [ ] Maliyet rakamlarını ve neyin para yaktığını söyleyebiliyorum.
- [ ] “Neden AWS” ve “senin katkın ne” cevaplarım hazır.
