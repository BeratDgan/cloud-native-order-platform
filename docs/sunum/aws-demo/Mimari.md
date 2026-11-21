# Sipariş Masası AWS mimarisi

```mermaid
flowchart LR
    Git[Git] --> J[Jenkins ve Trivy]
    J --> E[ECR image depoları]
    J --> H[Helm deploy]
    subgraph EKS[EKS · tek EC2 worker]
      H --> W[Web App]
      H --> O[Order Service]
      H --> U[User Service]
      E --> W
      E --> O
      E --> U
      B[Tarayıcıdan port-forward] --> W
      B --> I[Keycloak]
      W --> O
      O --> U
      O --> I
      I --> P[PostgreSQL · ayrı Keycloak veritabanı]
      O --> P
      P --> K[Outbox yayıncısı → Kafka KRaft]
      P --> D[pg_dump CronJob]
      X[External Secrets Operator] --> P
    end
    S[Secrets Manager] --> X
    P --- Disk[(Şifreli EBS)]
    D --> S3[(Özel S3 yedek alanı)]
    S3 --> R[demo-dr · ayrı PostgreSQL]
    T[Terragrunt ve Terraform] --> EKS
    T --> E
    T --> S3
```
