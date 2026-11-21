# Sunumdan önce ve canlı demo sırasında

1. Sunumu aç. Çevrimdışı anlatım için PDF ve `evidence` klasörünü hazır tut.
2. Canlı demo için proje kökünde aşağıdaki tek komutu çalıştır. Gerekirse mevcut worker grubunu bire çıkarır ve iki port-forward başlatır. AWS oturumun dolmuşsa önce `aws login --profile cloud-native-lab` komutuyla oturumu yenile.

   ```bash
   bash ops/aws-demo/present.sh
   ```

3. Terminalde her iki port için `Forwarding from` satırını bekle. Yerel Compose açıkken port çakışırsa yalnızca yerel web-app ve Keycloak'u durdur.

4. `http://localhost:3000` adresinden `demo-writer` ile giriş yap. Parolayı sunum öncesinde Secret'tan kendi terminalinde al. Bunu ekran paylaşımı dışında yap.

   ```bash
   kubectl --context eks-cloud-native-lab -n demo get secret orders-identity -o jsonpath='{.data.DEMO_WRITER_PASSWORD}' | base64 -d
   ```

5. Kullanıcı 7 ile bir sipariş ver ve kimliğini not al. Önceden kaydedilen Kafka ve geri dönüş kanıtlarında o prova siparişinin kimliğine işaret et. Yeni bir canlı siparişin kimliği eski yedekteki örnekten farklı olacaktır.
6. Jenkins ekranında yerelde `http://127.0.0.1:8090/job/order-platform/` adresinden AWS çalışması #4’ü aç. Gerekirse kullanıcı `lab-admin`, parola `.git/jenkins-demo/password` dosyasındadır.
7. Sunum bittiğinde Ctrl+C ile port-forward işlemlerini kapat. Worker sunuma kadar açık bırakılıyor. PostgreSQL ve Kafka diskleri aynı AWS bölgesinin belirli bir Availability Zone'unda. Worker sıfırlandıktan sonra yeni node farklı bir zone'a gelirse diskli pod'lar Pending kalabilir. Ara verirken worker'ı sıfıra çekmek EC2 maliyetini azaltır. EKS yönetim katmanı ve saklanan EBS/S3 verisi ücret üretmeye devam edebilir.

## Yedeği yeniden alıp doğrulamak için

```bash
job="orders-proof-$(date +%s)"
kubectl --context eks-cloud-native-lab -n demo create job "$job" --from=cronjob/orders-backup
kubectl --context eks-cloud-native-lab -n demo wait --for=condition=complete "job/$job" --timeout=180s
kubectl --context eks-cloud-native-lab -n demo logs "job/$job" -c upload
bash ops/aws-demo/restore.sh S3_URI SIPARIS_ID
```

Kayıtlı kanıt yeterliyse bu adımlar sunum sırasında gerekmez. Yerel yedek ve EKS kanıtlarının durumları için [sonuçları](evidence/Sonuclar.md) aç.
