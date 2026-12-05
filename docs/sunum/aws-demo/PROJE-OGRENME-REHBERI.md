# Sipariş Masası · Projeyi baştan sona öğrenme rehberi

Bu belge projeyi kendi ağzınla, notsuz anlatabilmen için yazıldı. Her bölüm aynı üç soruyu cevaplıyor:

1. **Ne?** Bu parça ne iş yapıyor?
2. **Neden?** Neden bu şekilde kuruldu, alternatifi neydi?
3. **Kanıt?** Çalıştığını nereden biliyorum, hangi sayı?

Sunum akışı ve canlı demo adımları için [PROVA-VE-DEMO-REHBERI.md](PROVA-VE-DEMO-REHBERI.md) ayrı. Bu belge onun arkasındaki bilgi.

**Okuma sırası önerisi.** Bölüm 0'ı ezberle. Bölüm 1–2 ile resmi kur. 3–13 arası her konunun derinliği. 14 rakam kartı, 15 sınırlar, 16 soru bankası. En sondaki "kendini test et" listesini cevapsız yanıtlayabiliyorsan hazırsın.

---

## İçindekiler

0. [30 saniyede ve 2 dakikada proje](#0--30-saniyede-ve-2-dakikada-proje)
1. [Büyük resim](#1--büyük-resim)
2. [Hikâye: iki aşama](#2--hikâye-iki-aşama)
3. [Uygulama: bir siparişin yolu](#3--uygulama-bir-siparişin-yolu)
4. [Altyapı: Terraform ve Terragrunt](#4--altyapı-terraform-ve-terragrunt)
5. [GitOps: Argo CD](#5--gitops-argo-cd)
6. [CI: Jenkins](#6--ci-jenkins)
7. [Service mesh: Istio](#7--service-mesh-istio)
8. [Canary: Argo Rollouts](#8--canary-argo-rollouts)
9. [Güvenlik: altı katman](#9--güvenlik-altı-katman)
10. [Gözlem: metrik, alarm, log](#10--gözlem-metrik-alarm-log)
11. [Ölçekleme: HPA ve VPA](#11--ölçekleme-hpa-ve-vpa)
12. [Veri ve dayanıklılık](#12--veri-ve-dayanıklılık)
13. [Maliyet](#13--maliyet)
14. [Rakam kartı](#14--rakam-kartı)
15. [Bilinen sınırlar ve üretimde ne değişirdi](#15--bilinen-sınırlar-ve-üretimde-ne-değişirdi)
16. [Soru bankası](#16--soru-bankası)
17. [Sorun giderme](#17--sorun-giderme)
18. [Komut kopya kâğıdı](#18--komut-kopya-kâğıdı)
19. [Sözlük](#19--sözlük)
20. [Kendini test et](#20--kendini-test-et)

---

## 0 · 30 saniyede ve 2 dakikada proje

### 30 saniye

> Sipariş Masası küçük bir sipariş uygulaması: üç Node.js servisi, PostgreSQL ve Kafka. Asıl konu uygulama değil, etrafındaki platform. Önce Azure AKS'te kurdum, sonra tamamını AWS EKS'e taşıdım. Bugün altyapı Terraform'da, kümedeki her şey Git'ten Argo CD ile geliyor. Istio ile şifreli trafik ve 80/20 bölme, Argo Rollouts ile hatalı sürümü kendiliğinden durduran canary, Kyverno ve NetworkPolicy ile güvenlik, Prometheus-Grafana-Loki ile gözlem, HPA ile ölçekleme, S3'e yedek ve geri yükleme var. Hepsini canlı test ettim.

### 2 dakika (sunumun iskeleti)

1. **Ne:** Sipariş alan bir web uygulaması. Tarayıcı → Istio gateway → web-app → order-service → PostgreSQL. Sipariş olayı Kafka'ya gider.
2. **Nerede:** AWS eu-north-1, EKS 1.35, iki m7i-flex.large worker. Altyapı Terraform + Terragrunt, dört birim.
3. **Nasıl dağıtılıyor:** Jenkins test eder, image'ı üretir, Trivy ile tarar, ECR'ye iter, image etiketini Git'e yazar. Kümeye Argo CD uygular. Jenkins kümeye dağıtım yapmaz.
4. **Güvenli mi:** Keycloak ile giriş (401/403/201), NetworkPolicy, Istio mTLS STRICT, Kyverno, Secrets Manager + Pod Identity, Trivy.
5. **Hata olursa:** Canary yeni sürüme trafiğin %20'sini verir, Prometheus'tan sadece canary'nin 5xx oranını ölçer, %5'i geçerse sürüm durur. Kafka düşerse sipariş yine alınır, olay outbox'ta bekler. Veri kaybolursa S3'teki yedek ayrı ortama 19 saniyede yüklenir.
6. **Ne öğrendim:** Bir aracın "Healthy" demesi işin yapıldığı anlamına gelmiyor. Her bileşeni çıktısıyla test ettim.

---

## 1 · Büyük resim

### Tek cümle

Git'teki tanımlardan kendini kuran, kendini düzelten ve hatalı sürümü kendisi durduran bir Kubernetes platformu; üzerinde gerçek bir sipariş uygulaması çalışıyor.

### Mimari

```
                    Mac (lab)                                    AWS eu-north-1
┌──────────────────────────────┐        ┌───────────────────────────────────────────────────────────┐
│ Jenkins :8090                │  push  │  ECR (3 depo, değiştirilemez etiket)                      │
│  test → build → Trivy → ECR ─┼───────►│                                                           │
│  → values-eks.yaml commit ───┼──┐     │  EKS 1.35 · node grubu lab-1a · 2 × m7i-flex.large · 1a   │
│                              │  │     │  ┌─────────────────────────────────────────────────────┐  │
│ kubectl port-forward ────────┼──┼────►│  │ argocd: Argo CD  ◄──── izler ──── GitHub (branch    │  │
│  3000 uygulama, 8081 Keycloak│  │     │  │                                 feat/eks-platform)  │  │
│  8080 Argo CD, 3001 Grafana  │  │     │  │ istio-system: istiod, ingressgateway (ClusterIP)    │  │
└──────────────────────────────┘  │     │  │ demo:                                                │  │
                                  │     │  │   web-app (Rollout) → order-service v1 (%80) / v2   │  │
               git push ──────────┘     │  │   (%20) → user-service, PostgreSQL, Kafka, Keycloak │  │
               (GitHub'a)               │  │   orders-backup CronJob ──► S3 (pg_dump)            │  │
                                        │  │ monitoring: Prometheus, Grafana, Alertmanager, Loki │  │
                                        │  │ kyverno, external-secrets, argo-rollouts, vpa       │  │
                                        │  └─────────────────────────────────────────────────────┘  │
                                        │  Secrets Manager ──(Pod Identity)──► ESO                  │
                                        │  S3: Terraform state · sipariş yedekleri                  │
                                        └───────────────────────────────────────────────────────────┘
```

### Klasör haritası (kodda nereye bakarım?)

| Klasör | İçinde ne var |
|---|---|
| [services/](../../../services/) | Üç Node.js servisi: `web-app`, `order-service`, `user-service`. Testler `test/` altında. |
| [helm/](../../../helm/) | Dört chart: üç servis + PostgreSQL. `values-aks.yaml` ve `values-eks.yaml` yan yana. |
| [infra/aws/](../../../infra/aws/) | AWS Terraform: `bootstrap`, `modules/{network,registry,eks}`, `live/lab/*` (Terragrunt). |
| [terraform/](../../../terraform/) | Azure dönemi Terraform kodu (AKS). |
| [argocd/eks/](../../../argocd/eks/) | `root.yaml` (eks-root), `project.yaml` (eks-lab), `apps/` altında 19 Application. |
| [gitops/eks-*](../../../gitops/) | Argo CD'nin uyguladığı düz manifestler: Istio kuralları, NetworkPolicy, Kyverno, ESO, alarm ve PodMonitor. |
| [platform/](../../../platform/) | Hazır chart'ların values dosyaları (Istio, monitoring, Loki, Alloy, Kyverno…). `platform/aws-demo/` Kafka, Keycloak, yedek CronJob, StorageClass. |
| [ops/aws-demo/](../../../ops/aws-demo/) | Betikler: `nodes.sh`, `jenkins.sh`, `images.sh`, `gitops-release.sh`, `present.sh`, `restore.sh`, `platform-bootstrap.sh`. |
| [Jenkinsfile](../../../Jenkinsfile) | CI hattı. |
| [labs/](../../../labs/) ve [tests/](../../../tests/) | Ayrı deneyler: NetworkPolicy, Kyverno, EBS disk; yük ve smoke testi. |

---

## 2 · Hikâye: iki aşama

Projeyi iki aşama olarak anlat: **Azure** ve **AWS**. AWS'yi bölme; ilk geçiş de platformun tamamlanması da tek AWS aşamasının içinde.

### Aşama 1 · Azure AKS (Ağustos – Eylül 2026)

- **CI:** GitHub Actions test eder, image'ı üretir, Trivy ile tarar, ACR'ye iter. Azure'a GitHub OIDC ile geçici kimlikle bağlanır (uzun ömürlü anahtar yok).
- **CD:** Argo CD, Git'teki Helm values'u AKS'e uygular.
- **Platform:** Istio (mTLS STRICT, order-service v1/v2 80/20), Argo Rollouts canary + Prometheus analizi, Kyverno, NetworkPolicy, Prometheus + Grafana + Alertmanager (e-posta alarmı), Loki + Alloy, HPA + VPA.
- **Gizli bilgi:** Key Vault + AKS Workload Identity + ESO.
- **Yedek:** Velero, PostgreSQL diskinin snapshot'ı, `demo-dr` namespace'ine geri yükleme; verifier pod `PG_VERSION` dosyasını buldu.
- **Altyapı:** Terraform, state Azure Storage'da.
- Azure ortamı kapatıldı; bu aşamanın kanıtları [docs/screenshots](../../screenshots/) altında.

### Aşama 2 · AWS EKS (Kasım – Aralık 2026, bugün)

Tek parça anlat ama içinde iki iş olduğunu bil:

- **Taşıma ve uygulamanın büyümesi:** Terraform + Terragrunt ile VPC, ECR, EKS; Keycloak ile giriş ve rol; Kafka KRaft + transactional outbox; pg_dump → S3 yedek ve `restore.sh`; Jenkins.
- **Platformun tamamlanması:** Azure'daki platform araçlarının hepsi EKS'e geldi ve kümeye kurulumun tamamı Git'e devredildi: Argo CD app-of-apps (eks-root + 19 uygulama), Istio 1.30, Argo Rollouts, Kyverno, kube-prometheus-stack, Loki + Alloy, VPA, NetworkPolicy (VPC CNI). Jenkins artık Helm ile dağıtmıyor, Git'e yazıyor.

**Değişen ve aynı kalanlar** (sunumdaki eşleme slaytı):

| İşlev | Azure | AWS | |
|---|---|---|---|
| Kubernetes | AKS | EKS 1.35 | değişti |
| Image deposu | ACR | ECR, değiştirilemez etiket | değişti |
| CI | GitHub Actions | Jenkins (Mac) | değişti |
| Gizli bilgi | Key Vault + Workload Identity + ESO | Secrets Manager + Pod Identity + ESO | değişti |
| Disk | Azure Disk | EBS gp3, şifreli | değişti |
| Yedek | Velero (disk snapshot) | pg_dump → S3 (mantıksal) | değişti |
| GitOps | Argo CD | Argo CD + Argo Rollouts | aynı |
| Mesh | Istio | Istio 1.30, native sidecar | aynı |
| Policy | Kyverno | Kyverno 1.20 | aynı |
| Gözlem | Prometheus, Grafana, Loki, Alloy | aynı | aynı |
| Ölçekleme | HPA + VPA | HPA + VPA (öneri modu) | aynı |

**Ana fikir:** Buluta bağlı parçalar değişti, Kubernetes üzerinde koşan platform aynı araçlarla geldi. Helm chart'larını yeniden yazmadım; her bulut kendi values dosyasını kullanıyor.

> **"Neden AWS'ye geçtin?" sorusu için:** Bu soruya kendi gerçek nedeninle cevap ver; belgede uydurmadım. Cevabı şu iskelete oturt: (1) asıl nedenin, (2) bunun projeye kazandırdığı: aynı platformu ikinci bir bulutta kurmak, neyin buluta bağlı neyin taşınabilir olduğunu gösterdi, (3) somut sonuç: altı parça değişti, beşi aynen geldi.

**Sayı:** 153 commit, 27 Ağustos – 5 Aralık 2026.

---

## 3 · Uygulama: bir siparişin yolu

### Parçalar

| Parça | Ne yapıyor | Port | Önemli uçlar |
|---|---|---|---|
| **web-app** | Arayüzü sunar, `/api/orders` isteklerini order-service'in `/orders` ucuna iletir (proxy). Keycloak girişini tarayıcıda başlatır. | 3000 | `/healthz`, `/rollout-test/fail` (canary testi) |
| **order-service** | Siparişi doğrular, token'ı kontrol eder, user-service'e sorar, PostgreSQL'e yazar, olayı Kafka'ya yayımlar. İki sürüm: v1 ve v2. | 8080 | `GET/POST /orders`, `GET /orders/:id`, `/healthz`, `/readyz`, `/metrics` |
| **user-service** | Kullanıcı ID'si için demo kullanıcı bilgisi döner. | 8080 | `GET /users/:id` |
| **PostgreSQL** | `orders` ve `order_events` tabloları; Keycloak'ın ayrı veritabanı. StatefulSet, EBS gp3. | 5432 | |
| **Kafka** | `orders.created` konusu. KRaft, tek süreç hem broker hem controller. `apache/kafka:4.1.1`. | 9092 | |
| **Keycloak** | `orders` realm'i; kullanıcılar `demo-writer`, `demo-reader`; rol `order-writer`. `26.6.3`. | 8080 (dışarıya 8081) | |

Hepsi `node:24-alpine` üzerinde, `USER 1000:1000` ile root olmayan kullanıcıyla çalışıyor.

### Bir sipariş adım adım

1. Tarayıcı `http://localhost:3000` açar (port-forward → Istio ingress gateway).
2. Kullanıcı "Giriş" der; web-app tarayıcıda Keycloak'a yönlendirir. **OIDC + PKCE** akışı: tarayıcı bir `code_verifier` üretir, hash'ini (`S256`) gönderir, dönüşte kodu token'la değiştirirken orijinalini gösterir. Böylece public client'ta client secret gerekmez.
3. Tarayıcı web-app'e `POST /api/orders` yollar, başlıkta `Authorization: Bearer <token>`.
4. web-app isteği order-service'e iletir; mesh içi VirtualService `order-service-mesh` v1'e %80, v2'ye %20 dağıtır. (Gateway'de doğrudan `/orders` ile gelen istek için `platform-ingress` aynı 80/20'yi uygular; yük testi bu yoldan yapıldı.)
5. order-service token'ı doğrular: imza (Keycloak JWKS, RS256), `issuer`, `audience = orders-api`, `exp`, `sub`. Token yok/bozuk → **401**. `order-writer` rolü yok → **403**.
6. user-service'ten kullanıcı bilgisini alır.
7. **Tek transaction:** `orders` tablosuna sipariş + `order_events` tablosuna bekleyen olay. Biri başarısızsa ikisi de geri alınır. Yanıt **201**.
8. Arka plan yayıncısı 2 saniyede bir bekleyen olayı alır, Kafka'ya yollar, onay gelince `published_at` doldurur.

### Kod okurken bilmen gerekenler

- Auth: [order-auth.js](../../../services/order-service/src/order-auth.js). `OIDC_ISSUER` ve `OIDC_JWKS_URL` verilmezse auth kapalı (yerel geliştirme için).
- Outbox: [postgres-order-repository.js](../../../services/order-service/src/postgres-order-repository.js), yayıncı: [order-events.js](../../../services/order-service/src/order-events.js).
- v1 ve v2 **aynı image**; farkı `version` etiketi ve `APP_VERSION` ortam değişkeni. Sipariş yanıtındaki `version`/`served_by` alanı hangi sürümün cevap verdiğini gösterir. Amaç trafik yönlendirmeyi göstermek, iki farklı kod değil.
- Testler: üç serviste toplam 21 test (`npm test`), Jenkins her build'de koşar.

---

## 4 · Altyapı: Terraform ve Terragrunt

### Dört birim, dört ayrı state

| Birim | Ne kuruyor |
|---|---|
| `bootstrap` | Terraform state için S3 bucket: versiyonlu, AES256 şifreli, public erişim kapalı. |
| `network` | VPC `10.40.0.0/16`, iki public subnet (`eu-north-1a: 10.40.0.0/24`, `eu-north-1b: 10.40.1.0/24`), internet gateway, rota. |
| `registry` | Üç ECR deposu, etiketler değiştirilemez (immutable). |
| `eks` | EKS 1.35, node grubu `lab-1a` (m7i-flex.large, 30 GB disk, ON_DEMAND, min 0 / max 2), add-on'lar, IAM rolleri, Pod Identity eşleşmeleri, Secrets Manager kaydı, yedek bucket'ı. |

- **State:** S3'te, `use_lockfile = true` ile S3'ün kendi kilidi (DynamoDB tablosu gerekmiyor; Terraform 1.10+ özelliği).
- **Terragrunt:** Her birim için ortak bir komut girişi. `eks` birimi network'ün çıktılarını (`subnet ID`'leri) `terraform_remote_state` ile okuyor.
- **Neden ayrı state?** Bir birimde hata yapınca diğerleri etkilenmez, plan küçük ve okunur kalır, EKS'i silip yeniden kurarken VPC ve ECR yerinde durur.

### EKS add-on'ları

| Add-on | Neden |
|---|---|
| `eks-pod-identity-agent` | Pod'lara IAM rolü vermek için (ESO, yedek işi, EBS sürücüsü). |
| `aws-ebs-csi-driver` | PVC istendiğinde EBS diski açıp bağlamak. |
| `vpc-cni` (NetworkPolicy açık) | Pod ağı; NetworkPolicy'yi de uygulayan bu. Ayrı Calico kurmadım. |
| `metrics-server` | HPA'nın CPU kullanımını okuyabilmesi için. |

### Önemli kararlar ve nedenleri

- **Node'lar tek AZ'de (eu-north-1a).** EBS diski bir AZ'ye bağlıdır, başka AZ'deki node'a takılamaz. PostgreSQL ve Kafka diskleri 1a'da. Node grubu küçülüp büyüdüğünde pod'lar diskine kavuşabilsin diye. Bedeli: AZ kesintisine dayanıklı değil (bkz. bölüm 15).
- **Kontrol düzlemi iki subnet'te.** EKS en az iki AZ'de subnet ister; node'lar sadece 1a'da.
- **Public subnet, NAT gateway yok.** NAT saatlik ücretli; lab bütçesinde gereksiz. Node'lar public subnet'te ama dışarıdan gelen trafik güvenlik grubuyla kapalı, uygulamaya LoadBalancer da açılmadı.
- **Kubernetes API'ye tek /32 IP.** `api_allowed_cidr` doğrulaması `/32` ile bitmeyen değeri reddeder.
- **Kimlik doğrulama modu `API`.** Erişim girişleri (access entries) ile; eski `aws-auth` ConfigMap'i kullanılmıyor.
- **`desired_size` Terraform'da yok sayılıyor** (`ignore_changes`). Günlük açma-kapama `nodes.sh` ile yapılıyor; Terraform bunu geri almaya çalışmasın diye.
- **Free tier tipi:** m7i-flex.large (2 vCPU, 8 GiB).

### StorageClass

- `orders-ebs-gp3`: şifreli gp3, `WaitForFirstConsumer` (disk, pod'un yerleştiği AZ'de açılır), `Retain` (PVC silinse de disk kalır). PostgreSQL ve Kafka için.
- `platform-ebs-gp3`: Prometheus ve Loki için; şifreli, `Delete` (bu veriler geçici, kaybı sorun değil).

---

## 5 · GitOps: Argo CD

### Ne?

Argo CD kümede çalışır, Git'i izler ve kümeyi Git'teki hale getirir. "İstenen durum" Git'te, "gerçek durum" kümede; fark varsa Argo CD kapatır.

### App-of-apps

Kümeye elle uyguladığım tek şey `eks-root` ([root.yaml](../../../argocd/eks/root.yaml)). O, `argocd/eks/apps` klasöründeki 19 Application'ı oluşturuyor. Toplam 20 uygulama.

Argo CD'nin kendisi ve External Secrets Operator bootstrap'ta bir kez Helm ile kuruldu ([platform-bootstrap.sh](../../../ops/aws-demo/platform-bootstrap.sh)). Argo CD kendini yönetmiyor.

### Sync wave sırası

| Wave | Uygulama | Neden bu sırada |
|---|---|---|
| −40 | `eks-namespaces` | Her şey namespace ister. |
| −30, −29, −28 | `istio-base` (CRD), `istiod`, `istio-ingressgateway` | Uygulama pod'ları doğarken sidecar enjeksiyonu hazır olmalı. |
| −25 | `kyverno`, `monitoring` (kube-prometheus-stack), `vpa` | CRD sahipleri: ClusterPolicy, PodMonitor/PrometheusRule, VPA. |
| −24 | `argo-rollouts` | Rollout CRD'si. |
| −20 | `loki`, `alloy` | Log altyapısı. |
| −15 | `eks-secrets` | ESO, Secrets Manager'dan PostgreSQL şifresini çeker. |
| −10 | `eks-platform` (Gateway, VirtualService, DestinationRule, PeerAuthentication, NetworkPolicy), `eks-policies` (Kyverno), `eks-observability` (alarm, PodMonitor, pano) | CRD'ler artık var; kurallar uygulanabilir. |
| −5 | `eks-runtime` (Kafka, Keycloak, yedek CronJob, StorageClass) | Uygulamanın bağımlılıkları. |
| 0 | `postgresql` | Veritabanı. |
| 1 | `user-service`, `order-service` | |
| 2 | `web-app` | En son; diğerleri hazır. |

Sürümler: Istio 1.30.3, kube-prometheus-stack 94.5.0, Kyverno chart 3.10.0, Argo Rollouts 2.43.12, Loki 7.7.0, Alloy 1.16.0, VPA (Fairwinds) 5.2.1, Argo CD chart 10.20.4.

### Ayarlar

- **`automated.prune: true`**: Git'ten silinen kaynak kümeden de silinir.
- **`automated.selfHeal: true`**: Kümede elle yapılan değişiklik geri alınır.
- **AppProject `eks-lab`**: Hangi repolardan (bu repo + 6 chart reposu) kaynak gelebileceğini sınırlar.
- **`ignoreDifferences`**:
  - web-app Rollout'unun `/spec/replicas` alanı. Replica sayısını HPA yönetiyor; Argo CD her seferinde 1'e çekmeye çalışmasın.
  - `platform-ingress` VirtualService'teki web-app ağırlıkları. Canary sırasında ağırlığı Argo Rollouts değiştiriyor; Argo CD geri almasın.
- **`ServerSideApply=true`** bazı uygulamalarda (büyük CRD'ler ve ortak sahiplik için).

### selfHeal neyi geri alır, neyi almaz? (iyi bir soru)

- **Service'i silersem:** 1–2 saniyede geri gelir. Demoda bunu gösteriyorum.
- **`kubectl set env` ile bir ortam değişkeni eklersem:** Geri **alınmaz**. Argo CD server-side diff kullanıyor; sadece kendi yönettiği alanları karşılaştırıyor. Başka bir "field manager"ın (kubectl) eklediği yeni alan Argo CD'nin alanı değil, fark sayılmıyor. Git'te olan bir alanı değiştirseydim geri alırdı.

---

## 6 · CI: Jenkins

### Neden Jenkins, neden Mac'te?

Lab'de CI'ı kendi makinemde tuttum: AWS anahtarları ve küme erişimi bir bulut CI servisine gitmiyor. Ücretsiz. Azure'da GitHub Actions kullanmıştım; iki farklı CI'ı da kurmuş oldum.

### Aşamalar ([Jenkinsfile](../../../Jenkinsfile))

Parametreler: `TARGET` (`local` veya `aws`), `SIMULATE_CANARY_FAILURE` (true/false). Aynı anda iki build koşmaz.

1. **Checkout:** Commit SHA'sı `REVISION` olur.
2. **Test:** Üç servis için `npm ci` + `npm test` (21 test).
3. **Build and scan** ([images.sh](../../../ops/aws-demo/images.sh)):
   - `linux/amd64` için build (Mac ARM, node'lar x86).
   - Trivy: `--severity HIGH,CRITICAL --ignore-unfixed --exit-code 1`. Düzeltmesi yayımlanmış ciddi açık varsa build durur.
   - Trivy veritabanı önce bir kez indirilir (yedek ayna ile), taramalar `--skip-db-update` ile koşar.
   - ECR'de o SHA zaten varsa yeniden build etmez, mevcut image'ı çekip yeniden tarar (etiket değiştirilemez).
   - Push 3 deneme.
4. **GitOps release** (sadece `aws`, [gitops-release.sh](../../../ops/aws-demo/gitops-release.sh)):
   - `helm/*/values-eks.yaml` içindeki image etiketini SHA ile değiştirir, commit + push.
   - Argo CD uygulamalarına "hard refresh" der, Git'teki yeni revizyonu Synced görene kadar bekler.
   - Deployment'ların rollout'unu bekler, web-app Rollout'unu `Healthy` veya `Degraded` olana kadar izler.
   - Canary analizi süresince gateway'e sentetik istek yollar (aşağıda neden).
   - Smoke test: web-app pod'unun içinden `order-service:8080/readyz` çağırır.

### "Jenkins kümeye dokunmuyor" ne kadar doğru? (dürüst cevap)

Jenkins **dağıtım yapmaz**: hiçbir manifest uygulamaz, `helm install` çalıştırmaz. Kümeye yazan tek şey Argo CD. Ama Jenkins kümeyi **okur**: sync durumunu bekler, Argo CD'ye refresh notu (annotation) koyar, port-forward açar ve smoke test yapar. Soru gelirse bunu açıkça söyle.

### Değiştirilemez etiket neden önemli?

Etiket = commit SHA ve üzerine yazılamaz. Git'teki bir commit'e bakınca kümede tam olarak hangi image'ın çalıştığını bilirsin. Geri dönmek = Git'te eski SHA'ya dönmek.

---

## 7 · Service mesh: Istio

### Ne?

Her uygulama pod'una bir Envoy proxy (sidecar) eklenir. Pod'lar arası trafik bu proxy'lerden geçer; şifreleme, yönlendirme ve metrik uygulamaya dokunmadan sağlanır.

### Kaynaklar ([gitops/eks-platform](../../../gitops/eks-platform/))

| Kaynak | Ne yapıyor |
|---|---|
| **Gateway** `order-gateway` | Ingress gateway'in 80. portunda HTTP karşılar. Gateway Service tipi ClusterIP; dışarıya port-forward ile açılıyor (LoadBalancer yok). |
| **VirtualService** `platform-ingress` | `/orders` → order-service v1 %80 / v2 %20. Geri kalan her şey → web-app stable %100 / canary %0 (bu ağırlığı Argo Rollouts değiştirir). |
| **VirtualService** `order-service-mesh` | Mesh içinden (web-app'ten) gelen istekler için de aynı 80/20. |
| **DestinationRule** `order-service` | `version: v1` ve `version: v2` etiketlerinden iki subset; `ISTIO_MUTUAL` TLS. |
| **PeerAuthentication** `default` (demo) | `mtls.mode: STRICT`. Sidecar'sız (sertifikasız) bağlantı reddedilir. |

### Ayarlar

- **Native sidecar** (`ENABLE_NATIVE_SIDECARS`): Sidecar, Kubernetes'in yerleşik "sidecar container" özelliğiyle başlıyor. Faydası: Job'lar (örneğin yedek işi) bitince sidecar takılı kalmıyor; uygulama başlamadan proxy hazır oluyor.
- **Access log JSON, stdout'a.** Loki'de görünür.
- **`enablePrometheusMerge`**: Sidecar, uygulamanın ve kendi metriklerini 15020 portunda birleştirir. Prometheus tek porttan toplar.

### Kanıt

Yük testi: **26.379 istek, 0 hata, 175,7 istek/sn. v1: 21.101 (%80,0), v2: 5.278 (%20,0).**

### Istio ile NetworkPolicy farkı

İkisi farklı katman. NetworkPolicy L3/L4'te çalışır, VPC CNI uygular, sidecar'dan bağımsızdır. Istio L7'de kimlik (mTLS sertifikası) ve şifreleme sağlar. Biri delinirse diğeri durur (defense in depth).

---

## 8 · Canary: Argo Rollouts

### Ne?

web-app bir Deployment değil, bir **Rollout**. Yeni sürüm gelince hepsini bir anda değiştirmez; trafiği adım adım verir ve her adımda metriğe bakar.

### Adımlar ([deployment.yaml](../../../helm/web-app/templates/deployment.yaml))

1. `setWeight: 20` → VirtualService'te canary %20.
2. `pause: 60s` → Prometheus 30 saniyede bir topluyor; analizden önce canary'nin en az iki ölçümü olsun.
3. `analysis` → AnalysisTemplate `istio-5xx-rate`: 15 saniyede bir, 3 ölçüm.
4. `setWeight: 50`, `pause: 30s`.
5. %100. Eski ReplicaSet kapanır.

Analiz başarısız olursa: Rollout **Degraded**, ağırlık %0'a döner, trafik stable'da kalır.

### Analiz sorgusu, satır satır ([analysis-template.yaml](../../../helm/web-app/templates/analysis-template.yaml))

```
canary pod'larının 5xx istek hızı  /  canary pod'larının toplam istek hızı
```

- `istio_requests_total{reporter="destination", destination_workload="web-app", pod=~"web-app-<canary-hash>-.*", response_code=~"5.*"}`: Sadece canary pod'larının aldığı 5xx'ler. `canary-hash`, Rollout'tan `podTemplateHashValue: Latest` ile geliyor.
- `rate(...[1m])`: Son bir dakikadaki saniye başı hız.
- `or vector(0)`: Hiç veri yoksa 0 say.
- `clamp_min(..., 0.001)`: Paydanın 0 olmasını engeller.
- `successCondition: result[0] <= 0.05`, `failureLimit: 0`: Tek bir ölçüm %5'i geçerse sürüm durur.

### Neden sentetik trafik?

İstek yoksa oran 0 çıkar ve bozuk sürüm de "başarılı" görünür. Jenkins analiz süresince `/rollout-test/fail` adresine 0,2 saniyede bir istek atıyor. Normal sürümde bu uç 200, `SIMULATE_CANARY_FAILURE=true` ile üretilen sürümde 503 döner.

### Kanıt

| Build | Durum | Sonuç |
|---|---|---|
| Jenkins #12, normal sürüm | Healthy | Analiz 0, 0, 0. %20 → %50 → %100. 2 dk 43 sn. |
| Jenkins #11, bilerek bozuk | Degraded | `Metric "istio-5xx-rate" assessed Failed due to failed (1) > failureLimit (0)`. Canary'de 5xx oranı 1,0 (%100). Stable etkilenmedi. 1 dk 46 sn. |

Kullanıcıya etkisi: en fazla trafiğin %20'si, en fazla yaklaşık bir dakika bozuk sürüme gitti.

### Bu konudaki ders (mutlaka anlat)

İlk denemede bozuk canary **geçti**. Nedenleri:

1. web-app container'ı 15020 portunu ilan etmiyordu. PodMonitor sadece o portu ilan eden pod'ları topluyor; web-app'in metriği hiç toplanmıyordu, sorgu hep 0 döndü.
2. Sorgu stable ve canary trafiğini karıştırıyordu; %20'lik canary hatası toplamda sulanıyordu.

Düzeltme: port eklendi, sorgu canary hash'iyle daraltıldı, `failureLimit: 0`, 60 saniye bekleme. Sonra #11 Degraded, #12 Healthy. Bunu ancak bilerek bozuk sürüm göndererek yakaladım.

### Istio 80/20 ile canary farkı

- order-service v1/v2 80/20: **sabit bir yönlendirme deneyi**. İki sürüm de kalıcı olarak çalışıyor.
- web-app canary: **geçici bir dağıtım süreci**. Yeni sürüm ya %100'e çıkar ya geri alınır.

---

## 9 · Güvenlik: altı katman

| Katman | Araç | Nasıl çalışıyor | Test |
|---|---|---|---|
| **Kimlik** | Keycloak OIDC | Tarayıcı PKCE ile token alır; order-service imza, issuer, audience (`orders-api`), süre ve `order-writer` rolüne bakar. | Token yok **401**, `demo-reader` **403**, `demo-writer` **201**. |
| **Ağ** | NetworkPolicy (VPC CNI) | `demo`'da varsayılan her şey kapalı (ingress + egress). Sonra tek tek izin. | order-service'e sadece web-app ve gateway ulaşabiliyor. |
| **Mesh** | Istio mTLS STRICT | Pod'lar arası trafik sertifikayla şifreli ve kimlikli. | Sidecar'sız istemci reddedilir. |
| **Kabul (admission)** | Kyverno | Root çalışan pod: `kyverno-demo`'da reddedilir (Deny), `demo`'da rapora düşer (Audit). | `tests/aks/root-pod.yaml` reddedildi. |
| **Gizli bilgi** | Secrets Manager + ESO + Pod Identity | Şifre AWS'de; ESO, sadece o kaydı okuyabilen IAM rolüyle çekip Kubernetes Secret yapar (1 saatte bir yeniler). | Kümede ve repoda uzun ömürlü AWS anahtarı yok. |
| **Tedarik zinciri** | Trivy + ECR | HIGH/CRITICAL ve düzeltmesi olan açık build'i durdurur. Etiket SHA, değiştirilemez. | Express açığı build'i durdurdu, yükseltme sonrası geçti. |

### NetworkPolicy ayrıntısı ([network-policies.yaml](../../../gitops/eks-platform/network-policies.yaml))

- `default-deny`: Tüm pod'lar, giriş ve çıkış kapalı.
- `allow-dns-and-istiod`: Herkes DNS (53) ve istiod'a (15012, 15017) çıkabilir.
- `allow-kubelet-probes`: 15020/15021 (sağlık kontrolü ve metrik).
- web-app: girişte sadece ingress gateway (3000); çıkışta sadece order-service (8080).
- order-service: girişte web-app ve gateway; çıkışta user-service, PostgreSQL (5432), Kafka (9092), Keycloak (JWKS).
- user-service: sadece order-service'ten.
- PostgreSQL: order-service, Keycloak ve yedek işinden.
- Kafka: order-service'ten ve kendinden.
- Yedek işi: PostgreSQL'e ve dışarıya 443 (S3).

**Ders:** İlk smoke test order-service pod'undan kendi Service'ine gidiyordu ve zaman aşımına uğradı; çünkü order-service'in order-service'e çıkış izni yok. Testi gerçek istemciden, web-app'ten yapacak şekilde değiştirdim. Politika doğru çalışıyordu, test yanlış yerdeydi.

### Kyverno ayrıntısı ([require-run-as-nonroot.yaml](../../../gitops/eks-kyverno/require-run-as-nonroot.yaml))

- Yeni CEL tabanlı `NamespacedValidatingPolicy`.
- Tüm container'lar (init ve ephemeral dahil) `runAsNonRoot: true` olmalı ve etkin `runAsUser` 0 olmamalı. Pod seviyesindeki ayar da hesaba katılıyor.
- **Neden demo'da Audit?** Uygulamayı bozmadan önce ne yakaladığını görmek için. Audit raporu ilk kurulumda Kafka, Keycloak ve yedek işinin root çalıştığını gösterdi; üçü de düzeltildi (Kafka ve Keycloak `runAsUser: 1000`, yedek `70`). "Policy benim kaçırdığımı buldu."

### Pod Identity kim için?

| Servis hesabı | Rol ne yapabilir |
|---|---|
| `external-secrets/external-secrets` | Sadece `cloud-native-lab/postgresql` secret'ını okumak. |
| `demo/orders-backup` | Sadece yedek bucket'ında `orders/*` yoluna yazmak. |
| `kube-system/ebs-csi-controller-sa` | EBS disk işlemleri. |

**Keycloak ile Pod Identity karıştırılmasın:** Keycloak uygulama kullanıcısını doğrular. Pod Identity bir pod'a AWS API'si için geçici kimlik verir.

### Dürüst sınırlar

- Uygulama HTTP; TLS'i Istio mTLS sağlıyor ama tarayıcı ile gateway arası düz HTTP (localhost port-forward). Üretimde gateway'de TLS sertifikası olur.
- Keycloak issuer'ı `http://localhost:8081` çünkü tarayıcı Keycloak'a port-forward ile ulaşıyor. Üretimde gerçek alan adı.

---

## 10 · Gözlem: metrik, alarm, log

### Metrik

- **kube-prometheus-stack:** Prometheus, Alertmanager, Grafana, kube-state-metrics, node-exporter, operator.
- Prometheus: 30 sn toplama, 24 saat / 3 GB saklama, 5 GiB EBS.
- **PodMonitor** `application-monitor`: `demo`'daki üç uygulamanın 15020 portundan `/stats/prometheus`. Uygulamaya ayrı metrik portu açmadan, sidecar'ın birleştirdiği metrikler.

### Alarm (3 kural, [application-alerts.yaml](../../../gitops/eks-observability/application-alerts.yaml))

| Alarm | Koşul | Süre |
|---|---|---|
| `ApplicationTargetDown` | Prometheus bir uygulama pod'una ulaşamıyor | 2 dk, critical |
| `HighHttp5xxRate` | Uygulamanın kendi `http_requests_total` metriğinde 5xx oranı %5'in üstünde (5 dk penceresi) | 2 dk, warning |
| `DemoPodRestarted` | demo'da pod yeniden başladı | warning |

Alertmanager bu lab'de dışarıya bildirim göndermiyor; Azure aşamasında e-posta kanalı kurulmuştu.

### Log

- **Alloy** her node'da (DaemonSet) container loglarını okur, Loki'ye yollar.
- **Loki** SingleBinary modda, tek pod, 3 GiB EBS, 72 saat saklama.
- Grafana'da Loki veri kaynağı tanımlı; Explore'dan LogQL ile sorgu.
- Kanıt sorgusu: `sum by (app) (count_over_time({namespace="demo"}[5m]))` → order-service 281, user-service 145, web-app 108, kafka 3.

### Bir arızayı nasıl takip ederim?

1. Alarm veya Grafana'da 5xx artışı → hangi servis?
2. Loki'de aynı servis ve zaman aralığı → hata satırı, request ID, durum kodu.
3. Gerekirse `kubectl describe pod` ve event'ler.

Metrik "sorun var mı?" sorusunu, log "neden?" sorusunu cevaplar.

### Ders: Loki "Healthy" ama yoktu

values dosyasında `deploymentMode: Monolithic` yazıyordu; chart 7.7.0'da böyle bir mod yok. Chart sadece bir Service üretti, StatefulSet oluşmadı. Argo CD "Synced, Healthy" gösterdi çünkü istenen her şey kurulmuştu; istenen şey yanlıştı. `SingleBinary` ile düzeldi. Artık Loki'yi sorguyla doğruluyorum.

---

## 11 · Ölçekleme: HPA ve VPA

- **HPA:** Dört iş yükü (order-service v1, v2, user-service, web-app Rollout) 1–3 pod, CPU hedefi %60. CPU bilgisini metrics-server verir.
- **VPA:** `updateMode: Off`. Sadece öneri verir, pod'a dokunmaz. Neden? HPA ve VPA aynı anda CPU'ya göre karar verirse birbirini bozar (VPA request'i büyütür, HPA'nın yüzdesi düşer…).
- **Node kapasitesi ayrı bir sınır.** HPA pod ister, node eklemez. Cluster Autoscaler veya Karpenter kurulu değil; 2 node dolarsa pod Pending kalır.

### Kanıt

- Yük altında dört HPA **42 saniye içinde** 1'den 3'e çıktı. order-service-v1 CPU %86 / hedef %60 (trafiğin %80'ini aldığı için ilk o).
- VPA önerileri: order-service-v1 93m, v2 78m, web-app 78m, user-service 49m CPU; bellek 100Mi. Mevcut istek 50m. Yani istekler biraz düşük; bir sonraki ayar turunun girdisi.

---

## 12 · Veri ve dayanıklılık

### PostgreSQL

- StatefulSet, tek replika, `orders-ebs-gp3` (şifreli, Retain).
- Şifre ESO'dan gelen `postgres-credentials` Secret'ında.
- Keycloak'ın kendi veritabanı ve kullanıcısı aynı PostgreSQL'de.
- Pod silinip yeniden açıldığında aynı disk bağlanır, veri yerinde.

### Transactional outbox (en çok sorulan konulardan)

**Problem:** "Siparişi veritabanına yaz, sonra Kafka'ya yolla" iki ayrı sistem. Biri başarılı diğeri başarısız olursa tutarsızlık (sipariş var olay yok, ya da olay var sipariş yok).

**Çözüm:** Olayı da aynı veritabanına, aynı transaction'da yaz.

```
BEGIN
  INSERT INTO orders ...                       -- sipariş
  INSERT INTO order_events (order_id, payload) -- bekleyen olay, published_at NULL
COMMIT
```

Yayıncı (2 saniyede bir, tur başına en fazla 10 olay):

```
BEGIN
  SELECT ... FROM order_events WHERE published_at IS NULL
    ORDER BY order_id LIMIT 1 FOR UPDATE SKIP LOCKED
  -- Kafka'ya gönder, onayı bekle
  UPDATE order_events SET published_at = now() WHERE order_id = ...
COMMIT
```

- `FOR UPDATE SKIP LOCKED`: Birden fazla order-service pod'u aynı satırı aynı anda almaz; kilitli satırı atlayıp sonrakine geçer.
- **Teslim garantisi: en az bir kez (at-least-once).** Kafka onayladı ama `UPDATE` yazılamadan pod düştüyse olay tekrar gider. Bu yüzden her olayda `eventId: order.created:<id>` var; tüketici tekrarı bununla ayıklar (idempotent tüketici).
- Mesaj anahtarı `orderId`: aynı siparişin olayları aynı partition'a gider, sıra korunur.
- `allowAutoTopicCreation: false`: Konu yanlış isimle kendiliğinden açılmasın.

**Kafka kapanırsa:** Sipariş yine 201 döner. Olay tabloda `published_at` boş bekler. Kafka dönünce yayıncı yeniden bağlanır ve gönderir. Demoda: Kafka pod'unu sil (yaklaşık 30 saniyelik pencere), sipariş ver, `psql` ile `published_at` boş, Kafka dönünce dolu.

### Kafka KRaft

- KRaft: Kafka metadata'yı ve controller seçimini ZooKeeper olmadan kendi Raft quorum'uyla yönetir. Kafka 4'te ZooKeeper tamamen kalktı.
- Lab'de tek süreç `broker,controller`, 2 GiB disk. Yüksek erişilebilirlik yok (bkz. bölüm 15).

### Yedek ve geri yükleme

| Adım | Ne |
|---|---|
| CronJob `orders-backup` | Her gün 02:00 UTC. |
| `pg_dump -Fc` | Sipariş veritabanını PostgreSQL'in sıkıştırılmış özel biçiminde döker. |
| aws-cli | Dump'ı S3'e yazar. Yetki Pod Identity'den, sadece `orders/*` yoluna. |
| S3 bucket | Özel, AES256 şifreli, 14 gün sonra silinir. |
| [restore.sh](../../../ops/aws-demo/restore.sh) | En son yedeği ayrı `demo-dr` namespace'inde geçici PostgreSQL'e `pg_restore` ile yükler; satır sayısı ve son sipariş ID'sini canlıyla karşılaştırır. |

**Kanıt:** Yedek 23 sn. Geri yükleme 19 sn, 6 siparişin 6'sı geldi. `demo-dr` test sonunda silindi.

**Neden Velero değil de pg_dump?** Bu lab'de korunması gereken tek veri PostgreSQL. Mantıksal yedek daha ucuz, buluta bağımsız (herhangi bir PostgreSQL'e yüklenir) ve içeriğiyle doğrulanabiliyor (SQL ile satır sayılıyor). Velero'yu Azure'da denedim: disk snapshot'ı geri geldi ama doğrulama sadece "dosyalar var" seviyesindeydi.

**Neden EBS varken S3?** EBS aynı diski tekrar bağlar; disk bozulursa veya silinirse yardım etmez. S3'teki dump bağımsız bir kopya.

### RPO ve RTO

- **RPO** (ne kadar veri kaybını göze alırım): Günlük yedek → en kötü durumda yaklaşık 24 saat.
- **RTO** (ne kadar sürede dönerim): Lab ölçümü 19 sn, ama küçük bir veritabanı için. Gerçek RTO'ya küme kurulumu, veri boyutu ve uygulamanın yeniden bağlanması da girer.
- **Kapsam dışı:** Keycloak veritabanı aynı PostgreSQL'de ama yedek sadece `orders` veritabanını alıyor. Kafka diski ve kümenin kendisi için ayrı kurtarma senaryosu yok; küme Git ve Terraform'dan yeniden kurulabilir.

---

## 13 · Maliyet

| Kalem | Değer |
|---|---|
| Kalan Free Plan kredisi | $94,19 (5 Aralık 2026), plan 5 Mayıs 2027'de biter |
| Node'lar açık günlük | ≈ $5,07 (EC2 $2,44 + EKS $2,40 + IP/disk/Secrets ≈ $0,20) → kredi ≈ 18 gün |
| Node'lar kapalı günlük | ≈ $2,55 (EKS kontrol düzlemi saatte $0,10 ağırlıklı) → kredi ≈ 37 gün |
| Azure tahmini (aynı yapı) | $218,95 / ay (tek D4ads v5 node 7/24, load balancer, disk, ACR) |

**Kurallar:** Sadece free-tier tipi (m7i-flex.large). LoadBalancer yok, erişim port-forward. NAT gateway yok. İş bitince `nodes.sh down`. Disklerdeki veri kalır, `nodes.sh up` ile birkaç dakikada geri gelir.

---

## 14 · Rakam kartı

| Konu | Sayı |
|---|---|
| Commit | 153 (27 Ağustos – 5 Aralık 2026) |
| Argo CD uygulaması | 20 (eks-root + 19) |
| Node | 2 × m7i-flex.large, eu-north-1a |
| Kubernetes | EKS 1.35 |
| Test | 21 |
| Istio yük testi | 26.379 istek, 0 hata, 175,7 rps, v1 21.101 / v2 5.278 |
| Canary | %20 → 60 sn → analiz 3 × 15 sn → %50 → 30 sn → %100; eşik %5 |
| Canary kanıt | #12 Healthy 0/0/0, 2 dk 43 sn; #11 Degraded, 1 dk 46 sn |
| HPA | 1 → 3 pod, 42 sn, hedef CPU %60 |
| VPA önerisi | v1 93m, v2 78m, web-app 78m, user 49m, 100Mi |
| Loki | 72 saat, 3 GiB; son 5 dk: order 281, user 145, web 108, kafka 3 |
| Prometheus | 30 sn toplama, 24 saat saklama |
| Yedek / geri yükleme | 23 sn / 19 sn, 6/6 satır |
| Kafka kesinti penceresi | ≈ 30 sn |
| selfHeal (Service silme) | 1–2 sn |
| Maliyet | $94,19 kredi; açık ≈ $5,07/gün, kapalı ≈ $2,55/gün; Azure tahmini $218,95/ay |

---

## 15 · Bilinen sınırlar ve üretimde ne değişirdi

Bu bölüm seni en zor sorulara karşı korur. Sınırı önce sen söylersen soru saldırı olmaktan çıkar.

| Lab'deki durum | Neden böyle | Üretimde |
|---|---|---|
| Node'lar tek AZ | EBS diski AZ'ye bağlı, bütçe | En az 3 AZ, node grupları AZ başına, veritabanı yönetilen servis (RDS Multi-AZ) |
| PostgreSQL kümede, tek replika | Maliyet, öğrenme | Amazon RDS / Aurora, otomatik yedek, point-in-time recovery |
| Kafka tek broker | Maliyet | 3+ broker, replikasyon faktörü 3, `min.insync.replicas=2` veya Amazon MSK |
| LoadBalancer yok, port-forward | Maliyet | AWS Load Balancer Controller + ALB/NLB, Route 53, ACM sertifikası, TLS |
| Keycloak issuer `localhost:8081` | Port-forward | Gerçek alan adı, HTTPS, Keycloak çoklu replika |
| Node autoscaler yok | 2 node yeterli | Karpenter veya Cluster Autoscaler |
| Jenkins Mac'te | Lab | Kümeye yakın, kalıcı CI (Jenkins on EKS, GitHub Actions + OIDC ile AWS) |
| Argo CD bir branch'i izliyor (`feat/eks-platform`) | Geliştirme branch'i | `main` + PR incelemesi, ortam başına ayrı values/overlay |
| Alertmanager bildirim kanalı yok (AWS) | Lab | Slack/PagerDuty/e-posta |
| Yedek günlük, sadece orders veritabanı | Lab | Daha sık + WAL arşivi (PITR), Keycloak veritabanı dahil, düzenli restore tatbikatı |
| Tek küme, tek ortam | Bütçe | dev/staging/prod ayrı küme veya hesap |
| Image imzası yok | Kapsam | cosign ile imzalama + Kyverno ile imza doğrulama, SBOM |
| VPA Off | HPA ile çakışmasın | Önerileri düzenli olarak request'lere taşımak |

---

## 16 · Soru bankası

Cevaplar kısa; sahnede bu uzunlukta konuş, soran isterse aç.

### Genel ve mimari

**Projenin amacı ne?**
Gerçek bir uygulama üzerinde, bir platformun Git'ten kurulup yönetilmesini, hatalara kendiliğinden tepki vermesini ve iki bulut arasında taşınmasını göstermek.

**Neden mikroservis? Bu kadar küçük uygulama için gerek var mı?**
Uygulama için şart değil; platform için gerekli. Servisler arası trafik olmadan mTLS, trafik bölme, NetworkPolicy ve dağıtık izleme gösterilemez. Bilerek küçük tuttum ki odak platformda kalsın.

**Neden Kubernetes?**
Aynı tanımları iki bulutta çalıştırabildim. Self-healing, ölçekleme ve bildirimsel (declarative) yönetim hazır geliyor. Taşımada bulut servisleri değişti, Kubernetes üstü aynı kaldı.

**Neden EKS, kendi kümeni kurmadın?**
Kontrol düzlemini AWS yönetiyor; ben platforma odaklandım. Bedeli saatte $0,10.

**Neden eu-north-1?**
Free-tier uyumlu tipler mevcut ve fiyatlar düşük. (Kendi seçim nedenin farklıysa onu söyle.)

**Terraform ile Helm'in farkı?**
Terraform bulut kaynaklarını (VPC, EKS, IAM, S3) yönetir. Helm Kubernetes içindeki uygulama tanımlarını paketler. Argo CD Helm chart'larını kümeye uygular.

**Terragrunt ne katıyor?**
Birimler arası ortak ayar ve komut girişi. Dört birim ayrı state ile, birbirinin çıktısını remote state'ten okuyor.

### GitOps ve CI/CD

**GitOps nedir, CI/CD'den farkı?**
Kümenin istenen hali Git'te durur; kümedeki bir ajan (Argo CD) onu çeker (pull). Klasik CD'de pipeline kümeye iter (push). GitOps'ta denetim izi Git geçmişi, geri dönmek `git revert`.

**Jenkins ve Argo CD aynı işi mi yapıyor?**
Hayır. Jenkins: test, build, tarama, image'ı ECR'ye koymak ve Git'e yeni etiketi yazmak. Argo CD: Git'teki hali kümeye uygulamak. Jenkins kümeyi sadece okuyor (durum bekleme, smoke test).

**App-of-apps neden?**
Tek bir kök uygulamayı kurunca geri kalan her şey Git'ten geliyor. Yeni bileşen eklemek = `apps/` klasörüne bir dosya.

**Sync wave neden gerekli?**
Sıra önemli: CRD'ler olmadan PodMonitor veya Rollout kurulamaz; Istio olmadan sidecar enjekte edilmez; şifre gelmeden PostgreSQL başlamaz.

**Biri kümede elle değişiklik yaparsa?**
selfHeal geri alır (Git'te tanımlı alanlar için). Demoda Service'i siliyorum, 1–2 saniyede geri geliyor. Git'te olmayan yeni bir alan eklenirse server-side diff onu fark saymıyor; bunu dürüstçe söyle.

**Kötü bir commit Git'e girerse?**
Canary web-app için kendini korur. Genel olarak: `git revert`, Argo CD eski hale döner. ECR etiketleri değişmediği için eski image hâlâ orada.

**Argo CD çökerse uygulama çöker mi?**
Hayır. Argo CD sadece uygular; çalışan pod'lar etkilenmez. Sadece yeni değişiklikler uygulanmaz.

**Secret Git'te mi?**
Hayır. Git'te sadece ExternalSecret tanımı var (hangi kayıttan hangi alan). Değer Secrets Manager'da. Grafana admin şifresi de bootstrap'ta rastgele üretiliyor.

**Neden ECR etiketleri değiştirilemez?**
Aynı etiket hep aynı image'ı gösterir; Git commit'i ile çalışan image birebir eşleşir, sessizce üzerine yazılamaz.

**Trivy neyi durduruyor, neyi değil?**
HIGH ve CRITICAL seviyede, düzeltmesi yayımlanmış açıkları durduruyor (`--ignore-unfixed`). Düzeltmesi olmayan açık build'i durdurmuyor; çünkü yapabileceğim bir şey yok ve hattı sonsuza dek kilitler.

### Istio ve canary

**mTLS STRICT neyi engelliyor?**
Sidecar'ı olmayan bir pod mesh'teki servislere düz HTTP ile bağlanamaz. Trafik şifreli ve iki taraf da sertifikayla kimlik gösteriyor.

**Sidecar performansı düşürmüyor mu?**
Her istek bir proxy'den daha geçer; milisaniye mertebesinde gecikme ve her pod'a küçük bir CPU/bellek maliyeti. Lab'de sidecar isteği 20m CPU / 64Mi. Alternatif: Istio ambient mode (sidecar'sız); sonraki adım olabilir.

**Canary ile blue-green farkı?**
Blue-green iki tam ortamı bir anda değiştirir. Canary trafiği yüzde yüzde verir ve metrikle karar verir; hatanın etkisi küçük kalır.

**Canary neden sadece web-app'te?**
Kapsam. Aynı yapı order-service'e de uygulanabilir; orada v1/v2 trafik bölme deneyini ayrı tutmak istedim.

**Analiz hangi metriğe bakıyor?**
Istio'nun `istio_requests_total` metriğinden, sadece canary pod'larının 5xx oranı. Pod adı canary'nin hash'iyle filtreleniyor.

**Trafik yoksa ne olur?**
Oran 0 çıkar, hatalı sürüm de geçer. Jenkins analiz süresince sentetik trafik üretiyor. Üretimde gerçek trafik olur; yine de "minimum istek sayısı" koşulu eklemek doğru olur.

**Hatalı sürüm ne kadar kullanıcıyı etkiledi?**
En fazla trafiğin %20'si, en fazla yaklaşık bir dakika.

**İlk denemede neden geçti?**
web-app 15020 portunu ilan etmediği için Prometheus onu hiç toplamadı; sorgu hep 0'dı. Ayrıca sorgu stable ve canary'yi karıştırıyordu. Port eklendi, sorgu daraltıldı.

### Güvenlik

**NetworkPolicy ile Istio aynı işi yapmıyor mu?**
Hayır. NetworkPolicy ağ katmanında (IP/port), Istio uygulama katmanında (kimlik, şifreleme). Biri delinirse diğeri durur.

**NetworkPolicy'yi kim uyguluyor?**
EKS'te VPC CNI add-on'unun NetworkPolicy özelliği. Ayrı Calico kurmadım. Yerel lab'de Calico ile denemiştim.

**Kyverno ile Pod Security Admission farkı?**
PSA hazır üç seviye sunar (privileged/baseline/restricted). Kyverno istediğim kuralı yazmama, Audit ile önce gözlemlememe ve raporlamama izin veriyor; ileride image imzası gibi kurallar da eklenebilir.

**Neden demo'da Audit, kyverno-demo'da Deny?**
Deny'ı ayrı bir namespace'te kanıtladım; uygulamanın çalıştığı yerde önce Audit ile ne yakaladığına baktım. Yakaladı: Kafka, Keycloak, yedek işi. Düzelttim. Sonraki adım demo'yu da Deny'a almak.

**PKCE neden?**
Tarayıcıdaki uygulama client secret saklayamaz. PKCE, yetkilendirme kodunun çalınıp başkası tarafından kullanılmasını engeller.

**Token'ı kim doğruluyor, web-app mi?**
order-service. web-app token'ı sadece iletiyor. Yetki kararı veriyi yazan serviste.

**401 ile 403 farkı?**
401: kim olduğunu bilmiyorum (token yok veya geçersiz). 403: kim olduğunu biliyorum ama yetkin yok (`order-writer` rolü yok).

**Pod Identity ile IRSA farkı?**
İkisi de pod'a IAM rolü verir. IRSA OIDC sağlayıcısı ve servis hesabı anotasyonu ister. Pod Identity daha yeni: EKS API'sinde bir eşleşme (association), küme başına OIDC ayarı yok, rol güven politikası sade.

**Kümeye kim erişebiliyor?**
Kubernetes API'si sadece benim /32 IP'imden. Kimlik doğrulama EKS access entries ile.

### Gözlem ve ölçekleme

**Neden 15020 portu?**
Istio sidecar uygulama ve proxy metriklerini 15020'de birleştiriyor (`enablePrometheusMerge`). Uygulamaya ayrı port açmadım. Ders: PodMonitor bu portu ilan eden container'ları buluyor; web-app ilan etmeyince toplanmadı.

**Alarm gelince ne yapıyorsun?**
Grafana'da etkilenen servisi bul, Loki'de aynı zaman aralığında log, gerekirse `kubectl describe` ve event'ler.

**HPA neden CPU'ya bakıyor, istek sayısına değil?**
metrics-server ile hazır ve basit. İstek sayısı için Prometheus Adapter veya KEDA gerekir; sonraki adım olabilir.

**HPA ile VPA birlikte çalışır mı?**
Aynı metriğe (CPU) göre ikisi de otomatik karar verirse kavga ederler. VPA'yı Off modda öneri için kullandım.

**Pod sayısı artıyor ama node dolarsa?**
Pod Pending kalır. Node autoscaler (Karpenter) kurulu değil; bilinen sınır.

### Veri

**Outbox nedir, neden?**
Sipariş ve olay aynı transaction'da veritabanına yazılır; ayrı bir yayıncı olayı Kafka'ya taşır. İki sistem arasında "biri oldu diğeri olmadı" tutarsızlığını engeller.

**Olay iki kez gidebilir mi?**
Evet, en az bir kez teslim. Kafka onayından sonra veritabanı güncellemesi yazılamadan düşerse. `eventId` ile tüketici tekrarı ayıklar.

**Neden Debezium/CDC değil?**
CDC (veritabanı logunu okuyup Kafka'ya yollamak) daha güçlü ama ayrı bir bileşen (Kafka Connect) ister. Bu ölçekte uygulama içi yayıncı yeterli ve anlaşılır.

**Birden fazla order-service pod'u aynı olayı yollamaz mı?**
`FOR UPDATE SKIP LOCKED` sayesinde bir satırı aynı anda tek pod alır.

**Kafka'yı kim tüketiyor?**
Bu projede tüketici servis yok; olayın güvenle yayımlandığını gösterdim. Kanıt Kafka'daki mesaj ve `published_at`. Örnek tüketici: bildirim veya stok servisi.

**ZooKeeper neden yok?**
KRaft modunda Kafka metadata'yı kendi Raft quorum'uyla yönetiyor; Kafka 4'te ZooKeeper tamamen kaldırıldı.

**Veritabanı neden RDS değil?**
Maliyet ve öğrenme. StatefulSet, PVC, EBS ve yedeği kendim yönetmek istedim. Üretimde RDS seçerim.

**Yedeği nasıl doğruluyorsun?**
Ayrı namespace'e geri yükleyip SQL ile satır sayısı ve son ID'yi canlıyla karşılaştırıyorum. "Dosya S3'te var" yetmez.

**RPO/RTO?**
RPO ≈ 24 saat (günlük yedek). Lab RTO 19 sn ama küçük veriyle; gerçek RTO'ya küme ve veri boyutu girer.

### Maliyet ve operasyon

**Ne kadar tutuyor?**
Node'lar açıkken günde ≈ $5, kapalıyken ≈ $2,5. Kalan kredi $94,19. Azure'da aynı yapı ayda ≈ $219 tahmin edildi.

**Node'ları kapatınca veri gider mi?**
Hayır. EBS diskleri `Retain` ve kalıyor; node'lar gelince pod'lar aynı diske bağlanıyor. Bu yüzden tüm node'lar disklerle aynı AZ'de.

**Bir node ölürse?**
İkinci node'a pod'lar taşınır (aynı AZ olduğu için diskler de takılabilir). İki node da giderse node grubu yenisini açar. AZ'nin tamamı giderse lab ayakta kalmaz; bilinen sınır.

**Kümeyi silsen ne kadar sürede geri kurarsın?**
Terraform ile EKS, `platform-bootstrap.sh` ile Argo CD, sonra Argo CD her şeyi Git'ten kurar. Veri için S3 yedeğinden geri yükleme.

### Zor ve kişisel sorular

**En zor kısım neydi?**
"Healthy" görünen ama çalışmayan şeyleri bulmak: Loki, canary analizi, NetworkPolicy smoke testi. Hepsini çıktıyla test ederek buldum.

**Tekrar yapsan neyi farklı yapardın?**
İlk günden her bileşen için bir doğrulama testi yazardım (Loki'ye sorgu, canary'ye bozuk sürüm). Ve Argo CD'yi baştan `main` + PR akışıyla kurardım.

**Bu projede senin kattığın ne?**
Bu soruyu kendi cümlenle cevapla: hangi kararları sen verdin, hangi hataları sen buldun. Bölüm 8, 9 ve 10'daki dersler bunun en iyi örnekleri.

**Bilmediğin bir soru gelirse:**
"Bunu bu projede denemedim; şöyle yaklaşırdım…" de ve bölüm 15'teki üretim tablosuna bağla. Uydurma.

---

## 17 · Sorun giderme

| Belirti | İlk bakılacak yer |
|---|---|
| Pod `Pending` | `kubectl describe pod`: event'ler, node kapasitesi, PVC, AZ uyumu. Node'lar kapalı olabilir: `nodes.sh status`. |
| `ImagePullBackOff` | Image etiketi ECR'de var mı, node rolünde ECR çekme izni. |
| `CrashLoopBackOff` | `kubectl logs --previous`, ortam değişkenleri, bağımlılık (PostgreSQL, Keycloak) hazır mı. |
| Argo CD `OutOfSync` | `argocd app diff` veya UI'da diff; sync wave'de takılan bir önceki uygulama. |
| Argo CD `Healthy` ama iş yok | Gerçek çıktıyı test et (Loki dersi). |
| ExternalSecret `Ready` değil | SecretStore durumu, Pod Identity eşleşmesi, kayıt adı. |
| 401 | Token yok, süresi dolmuş, issuer/audience uyuşmuyor. |
| 403 | Kullanıcıda `order-writer` rolü yok. |
| Olay Kafka'da yok | `order_events` tablosunda `published_at` boş mu, order-service logunda `order_events.publish_failed`, Kafka pod'u. |
| Canary analizi hep 0 | Pod 15020'yi ilan ediyor mu, Prometheus'ta hedef var mı, trafik var mı. |
| Servisler arası zaman aşımı | NetworkPolicy: kaynak pod'un çıkış, hedefin giriş izni var mı. |
| Port-forward düştü | `present.sh`'ı yeniden başlat. "lost connection to pod" pod yeniden başlayınca normal. |

---

## 18 · Komut kopya kâğıdı

```bash
# kubectl komutlarında bağlam: --context eks-cloud-native-lab

# Node'lar
bash ops/aws-demo/nodes.sh status
bash ops/aws-demo/nodes.sh up       # 2 worker
bash ops/aws-demo/nodes.sh down     # 0 worker

# Sunum bağlantıları (3000 uygulama, 8081 Keycloak, 8080 Argo CD, 3001 Grafana, 9090 Prometheus)
bash ops/aws-demo/present.sh --check
bash ops/aws-demo/present.sh

# Jenkins (http://127.0.0.1:8090)
bash ops/aws-demo/jenkins.sh

# Genel durum
kubectl get nodes
kubectl -n argocd get applications
kubectl -n demo get pods,hpa,rollout
kubectl argo rollouts get rollout web-app -n demo

# selfHeal demosu
kubectl -n demo delete service user-service
kubectl -n demo get service user-service -w

# Kyverno reddi
kubectl apply -f tests/aks/root-pod.yaml

# Yetki (401 beklenir)
curl -s -w ' HTTP %{http_code}\n' -X POST http://127.0.0.1:3000/api/orders -H 'content-type: application/json' -d '{"userId":7,"product":"Demo Coffee","quantity":1}'

# Outbox
kubectl -n demo exec postgresql-0 -c postgresql -- sh -c 'PGPASSWORD="$POSTGRES_PASSWORD" psql -U "${POSTGRES_USER:-postgres}" -d orders -c "select order_id, published_at from order_events order by order_id desc limit 3"'

# Geri yükleme
bash ops/aws-demo/restore.sh

# Kredi
aws --profile cloud-native-lab --region us-east-1 freetier get-account-plan-state
```

---

## 19 · Sözlük

| Terim | Kısa anlamı |
|---|---|
| **Pod** | Kubernetes'te çalışan en küçük birim; bir veya birkaç container. |
| **Deployment / ReplicaSet** | Durumsuz pod'ların sayısını ve sürüm geçişini yönetir. |
| **StatefulSet** | Kimliği ve diski korunması gereken pod'lar (PostgreSQL, Kafka). |
| **PVC / PV / StorageClass** | Disk talebi / gerçek disk / diskin nasıl açılacağı. |
| **Service** | Pod'lar değişse de sabit ağ adı. |
| **Namespace** | Kümede mantıksal bölme. |
| **Helm chart / values** | Kaynak şablonu / ortama özel değerler. |
| **CRD** | Kubernetes'e yeni kaynak türü eklemek (Rollout, VirtualService…). |
| **GitOps** | İstenen hal Git'te, kümedeki ajan onu çeker. |
| **Sync wave** | Argo CD'de uygulama sırası. |
| **selfHeal / prune** | Elle değişikliği geri al / Git'ten silineni kümeden sil. |
| **Sidecar** | Uygulama yanında çalışan yardımcı container (Envoy). |
| **mTLS** | İki tarafın da sertifika gösterdiği şifreli bağlantı. |
| **VirtualService / DestinationRule** | Istio'da yönlendirme kuralı / hedef grupları ve bağlantı ayarı. |
| **Canary** | Yeni sürüme trafiği kademeli verip metrikle karar vermek. |
| **AnalysisTemplate** | Canary'de hangi metriğin nasıl ölçüleceği. |
| **NetworkPolicy** | Pod'lar arası IP/port seviyesinde izin listesi. |
| **Admission controller** | Kaynak kümeye kaydedilmeden önce kontrol eden bileşen (Kyverno). |
| **OIDC / PKCE** | Kimlik doğrulama protokolü / tarayıcı uygulamaları için kod çalınmasına karşı ek adım. |
| **JWT / JWKS** | İmzalı token / imzayı doğrulamak için açık anahtar listesi. |
| **ESO** | External Secrets Operator: bulut kasasındaki gizli bilgiyi Kubernetes Secret'a taşır. |
| **Pod Identity** | EKS'te bir pod'a geçici IAM rolü verme yolu. |
| **HPA / VPA** | Yatay (pod sayısı) / dikey (pod kaynağı) ölçekleme. |
| **PodMonitor** | Prometheus'a hangi pod'lardan metrik toplanacağını söyler. |
| **LogQL / PromQL** | Loki / Prometheus sorgu dili. |
| **Transactional outbox** | Olayı veriyle aynı transaction'da yazıp sonra yayımlamak. |
| **At-least-once** | Mesaj en az bir kez gider, tekrar olabilir. |
| **KRaft** | ZooKeeper'sız Kafka metadata yönetimi. |
| **RPO / RTO** | Göze alınan veri kaybı süresi / geri dönme süresi. |
| **Terraform state** | Terraform'un gerçek kaynaklarla eşleştirme kaydı. |
| **Immutable tag** | Üzerine yazılamayan image etiketi. |

---

## 20 · Kendini test et

Cevaplarına bakmadan yüksek sesle cevapla. Takıldığın sorunun bölümünü tekrar oku.

1. Bir sipariş tarayıcıdan veritabanına ve Kafka'ya kadar hangi adımlardan geçer? (3)
2. 401 ile 403'ü hangi servis, neye bakarak verir? (3, 9)
3. Terraform'u neden dört state'e böldün? Node'lar neden tek AZ'de? (4)
4. eks-root ne yapar? İstio neden Kyverno'dan önce, web-app neden en sonda kurulur? (5)
5. selfHeal neyi geri alır, neyi almaz, neden? (5)
6. Jenkins kümeye dokunuyor mu? Tam olarak ne yapıyor? (6)
7. Trivy hangi açıkta build'i durdurur, hangisinde durdurmaz? (6)
8. Istio 80/20 ile web-app canary'si arasındaki fark ne? (7, 8)
9. Canary adımlarını ve analiz sorgusunu anlat. Neden sentetik trafik var? (8)
10. Bozuk canary ilk denemede neden geçti? (8)
11. NetworkPolicy ile mTLS neden ikisi birden var? (9)
12. Kyverno neden demo'da Audit? Ne yakaladı? (9)
13. ESO şifreyi nereden, hangi kimlikle alıyor? (9)
14. Loki "Healthy" görünüp neden çalışmıyordu? (10)
15. HPA ile VPA neden birlikte otomatik çalıştırılmaz? (11)
16. Outbox'ı anlat. Olay iki kez gidebilir mi, ne yapılır? (12)
17. Yedeği nasıl doğruluyorsun? RPO ve RTO nedir? (12)
18. Node'lar açık/kapalı günlük maliyet ve kredinin süresi? (13)
19. Bu lab'i üretime alsan ilk değiştireceğin beş şey? (15)
20. Projenin sana öğrettiği en önemli şey? (0, 8, 10)
