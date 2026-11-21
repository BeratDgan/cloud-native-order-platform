# AWS üzerinde External Secrets Operator

Akış: Secrets Manager → ESO → `demo/postgres-credentials` Kubernetes Secret.
PostgreSQL chart'ı bu Secret'ın `username` ve `password` alanlarını kullanır.

Terraform, secret kaydını ve ESO için yalnızca bu kaydı okumaya izin veren IAM
rolünü oluşturur. Secret'ın değeri Terraform tarafından yönetilmez.

## 1. İlk kullanıcı adı ve parolayı AWS'ye kaydet

Proje kökünde çalıştır:

```bash
python3 ops/init-aws-postgresql-secret.py
```

Komut `orders_admin` kullanıcısı için rastgele parola üretir, sadece çalıştıran
kullanıcının okuyabildiği geçici dosya üzerinden AWS'ye gönderir ve dosyayı
kapatırken siler. Parola ekrana, komut argümanlarına veya repo dosyasına yazılmaz.
AWS hatası olursa komut başarısız olur. Mevcut bir secret sürümü varsa hiçbir
değeri değiştirmeden çıkar. Bu komut ilk kurulum içindir, parola rotasyonu yapmaz.

## 2. ESO'yu kur

```bash
helm upgrade --install external-secrets external-secrets \
  --repo https://charts.external-secrets.io \
  --version 2.15.0 \
  --kube-context eks-cloud-native-lab \
  --namespace external-secrets --create-namespace \
  -f platform/external-secrets/values-eks.yaml \
  --wait --timeout 5m
```

Namespace ve controller ServiceAccount adı `external-secrets` olmalıdır;
Terraform'daki Pod Identity eşleştirmesi bu isimlere bağlıdır.
ServiceAccount'a IRSA annotation'ı veya SecretStore'a `auth.serviceAccountRef`
eklemeyin: burada ESO controller'ının Pod Identity kimliği kullanılıyor.

## 3. AWS kaydını Kubernetes Secret'a eşleştir

Helm kurulumu başarılı olduktan sonra:

```bash
kubectl --context eks-cloud-native-lab apply -f gitops/eks-external-secrets/namespace.yaml
kubectl --context eks-cloud-native-lab apply -f gitops/eks-external-secrets/secret-store.yaml -f gitops/eks-external-secrets/postgres-external-secret.yaml
kubectl --context eks-cloud-native-lab -n demo wait --for=condition=Ready externalsecret/postgres-credentials --timeout=120s
kubectl --context eks-cloud-native-lab -n demo get secretstore,externalsecret
kubectl --context eks-cloud-native-lab -n demo get secret postgres-credentials
```

Beklenti: SecretStore ve ExternalSecret `Ready=True`; Kubernetes Secret'ında
`DATA=2`. Son `get secret` komutu değerleri göstermez. Kontrol başarısızsa önce
`kubectl describe secretstore` ve `kubectl describe externalsecret` ile nedenini
inceleyin. Secret değerlerini döken `-o yaml` veya `get-secret-value` çıktısını
dokümantasyona veya sohbete kopyalamayın.

`SecretStore`: ESO'nun hangi servis/bölgeye bağlanacağını tarif eder.
`ExternalSecret`: AWS kaydındaki alanları Kubernetes Secret anahtarlarına eşler.
AWS'deki tek JSON kaydının `username` ve `password` alanları ayrı ayrı alınır.
İlk eşitleme hemen, sonraki kontroller saatte bir yapılır.

Bu dosyalar şimdilik elle uygulanır; `gitops` dizininde durmaları kendiliğinden
ArgoCD senkronizasyonu başlatmaz. ArgoCD bağlantısı ayrıca kurulacaktır.

## Parola değişiklikleri ve silme davranışı

ESO'nun Kubernetes Secret'ını güncellemesi PostgreSQL içindeki kullanıcının
parolasını değiştirmez. Özellikle mevcut veri diskiyle çalışan PostgreSQL'de
parola rotasyonu ayrıca koordine edilmelidir.

`deletionPolicy: Retain`, kaynak AWS kaydı kaybolursa mevcut Kubernetes Secret'ını
korumayı amaçlar. `creationPolicy: Owner` nedeniyle ExternalSecret nesnesi
silinirse ona ait Kubernetes Secret da silinebilir.

Terraform ile AWS secret kaydı silinirse yedi günlük kurtarma süresi vardır;
bu sürede aynı adla yeniden oluşturmak yerine silmeyi geri almak gerekir.

Kaynak: [ESO AWS Pod Identity](https://external-secrets.io/latest/provider/aws-access/#eks-pod-identity-setup)
