# EKS üzerinde kalıcı disk deneyi

Amaç: Pod yeniden oluşturulduğunda aynı PVC üzerinden dosyanın okunabildiğini
görmek. Bu bir yedekleme veya veritabanı kurtarma testi değildir.

Ön koşul: EBS CSI Driver ve Pod Identity Agent kurulu olmalı, EBS controller'a
disk izinlerini taşıyan IAM rolü atanmış olmalı.

Bu deney AWS'de gerçek, şifreli bir 1 GiB gp3 EBS diski oluşturur ve depolama
kullanımı krediden tüketebilir. İş bitince aşağıdaki temizlik adımını uygulayın.

## Dosyalar ne işe yarıyor?

| Dosya | Görevi |
| --- | --- |
| `namespace.yaml` | Deneyi `storage-lab` adlı ayrı bir alanda tutar. |
| `storageclass.yaml` | Diskin EBS sürücüsüyle, gp3 tipinde oluşturulacağını söyler. |
| `pvc.yaml` | Bu tarif üzerinden 1 GiB disk talep eder. |
| `pod.yaml` | Talep edilen diski `/data` dizininde kullanır. |

StorageClass bir disk değildir; disk oluşturma tarifidir. PVC disk talebidir.
Talep karşılanınca Kubernetes'te PV (PersistentVolume) kaydı, AWS'de EBS diski
oluşur. Bu deneyde PV'yi elle yazmıyoruz; sürücü sağlar.

`WaitForFirstConsumer`, disk oluşturmayı onu kullanacak pod'un yerleşimi belli
olana kadar bekletir. Böylece disk uygun availability zone'da oluşturulur.
PVC'nin pod oluşturulmadan önce `Pending` olması bu ayarla beklenir.

`ReadWriteOnce`, diskin aynı anda tek node üzerinden okuma/yazma için
bağlanabileceğini belirtir; tek pod kısıtlaması değildir.

## 1. Oluştur ve kontrol et

Komutları proje kökünden çalıştırın:

```bash
kubectl --context eks-cloud-native-lab apply -f labs/aws-storage/namespace.yaml
kubectl --context eks-cloud-native-lab apply -f labs/aws-storage/storageclass.yaml -f labs/aws-storage/pvc.yaml -f labs/aws-storage/pod.yaml
kubectl --context eks-cloud-native-lab -n storage-lab wait --for=condition=Ready pod/disk-check --timeout=180s
kubectl --context eks-cloud-native-lab -n storage-lab get pod,pvc
```

Beklenti: Pod `1/1 Running`, PVC `Bound`. Bekleme zaman aşımına uğrarsa
başarılı saymayın; hatayı şu çıktılardan inceleyin:

```bash
kubectl --context eks-cloud-native-lab -n storage-lab describe pvc test-data
kubectl --context eks-cloud-native-lab -n storage-lab describe pod disk-check
```

## 2. Diske veri yaz

```bash
kubectl --context eks-cloud-native-lab -n storage-lab exec disk-check -- sh -c 'echo "Bu veri ilk pod tarafindan yazildi." > /data/proof.txt && sync'
kubectl --context eks-cloud-native-lab -n storage-lab exec disk-check -- cat /data/proof.txt
```

## 3. Yalnızca pod'u yeniden oluştur

PVC'yi silmeyin. Yeni pod aynı PVC'yi kullanacak.

```bash
kubectl --context eks-cloud-native-lab -n storage-lab delete pod disk-check --wait=true
kubectl --context eks-cloud-native-lab apply -f labs/aws-storage/pod.yaml
kubectl --context eks-cloud-native-lab -n storage-lab wait --for=condition=Ready pod/disk-check --timeout=180s
kubectl --context eks-cloud-native-lab -n storage-lab exec disk-check -- cat /data/proof.txt
```

Beklenti: Dosyayı yeniden yazmadan aynı metni okuyabilmek. Pod'un başlangıç
komutu dosya oluşturmaz; bu nedenle okuduğumuz metin önceki pod'dan kalan veridir.

## 4. Deney bitince temizle

Bu StorageClass `reclaimPolicy: Delete` kullanır. PVC silinince test verisi ve
ilgili EBS diski de silinir. Aşağıdaki işlemler yalnızca bu deney içindir.

Önce disk ve PV kimliklerini kaydedin:

```bash
lab_pv=$(kubectl --context eks-cloud-native-lab -n storage-lab get pvc test-data -o jsonpath='{.spec.volumeName}')
lab_volume=$(kubectl --context eks-cloud-native-lab get pv "$lab_pv" -o jsonpath='{.spec.csi.volumeHandle}')
```

Sonra pod'u, PVC'yi ve deney tanımlarını silin:

```bash
kubectl --context eks-cloud-native-lab -n storage-lab delete pod disk-check --wait=true
kubectl --context eks-cloud-native-lab -n storage-lab delete pvc test-data --wait=true
kubectl --context eks-cloud-native-lab wait --for=delete "pv/$lab_pv" --timeout=180s
kubectl --context eks-cloud-native-lab delete -f labs/aws-storage/storageclass.yaml -f labs/aws-storage/namespace.yaml
aws ec2 describe-volumes --profile cloud-native-lab --region eu-north-1 --volume-ids "$lab_volume"
```

Son AWS sorgusunda `InvalidVolume.NotFound` beklenir; bu disk silinmiştir.
Disk hâlâ görünüyorsa silme işlemi tamamlanmamıştır. Yetki/oturum hatası ise
silindiğinin kanıtı değildir. Kontrolü tamamlayın; namespace silinmesi tek
başına AWS diskinin silindiğini doğrulamaz.

Kaynaklar:
- [Kubernetes StorageClass](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- [AWS EBS CSI Driver](https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html)
