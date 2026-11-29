# TAL Craftsmen — AWS CloudCraft Challenge

Infrastructure AWS en **Terraform**, région **eu-west-3 (Paris)**, deux zones de disponibilité. Documentation rédigée en français ; les noms des services et paramètres AWS restent en anglais.

> **Périmètre** : seule l'infrastructure primaire est déployable. Le Disaster Recovery (DR) interrégional est **documenté mais non implémenté et non testé** dans cette version, conformément à la limitation du challenge.

## Architecture

```text
                              Internet
                                 |
                          Internet Gateway
                                 |
                   ALB public (AZ a + AZ b)
                                 |
                    +------------+------------+
                    |                         |
              ECS Fargate (a)           ECS Fargate (b)
               subnet privé              subnet privé
                    |                         |
                    +-----------+-------------+
                                |
                  RDS PostgreSQL (subnets isolés)
                      Multi-AZ primary + standby

       Sortie Internet ECS : NAT Gateway régional (2 AZ actives)
       Logs applicatifs : CloudWatch Logs
       Audit API AWS : CloudTrail -> S3 privé chiffré KMS
       Alertes : CloudWatch Alarms -> SNS -> email (Teams/Slack optionnel)
```

**Important :** ce schéma est conceptuel. L'ALB est réparti sur les subnets publics ; les instances RDS sont placées dans le DB subnet group privé. Les subnets de la base n'ont aucune route Internet.

## Contenu

| Fichier | Objectif |
|---|---|
| `network.tf` | VPC, 2 AZ, trois niveaux de subnets, IGW, NAT régional et routes |
| `security.tf` | Security Groups ALB, ECS et RDS |
| `database.tf` | RDS PostgreSQL, Multi-AZ, sauvegardes 7 jours, mot de passe admin géré par AWS |
| `registry.tf` | ECR, scan d'images et rétention des dernières images |
| `ecs.tf` | ALB, ECS Fargate, IAM, task definition et service conditionnel |
| `scaling.tf` | Auto Scaling CPU 60 % et mémoire 70 % |
| `monitoring.tf` | CloudWatch, SNS, alertes CPU/RAM, ALB, RDS, AWS Budget optionnel |
| `cloudtrail.tf` | Audit des événements de gestion, S3 privé, KMS et rétention |
| `.github/workflows/` | Contrôles Terraform et build ECR manuel ; pas de `terraform apply` en CI |
| `docs/presentation-jury.md` | Script de présentation de l'infrastructure et des arbitrages |
| `docs/architecture-et-bareme.md` | Correspondance avec les critères officiels |
| `docs/deploiement-et-exploitation.md` | Procédure de déploiement, alertes et destruction |
| `docs/disaster-recovery.md` | DR à froid proposé, **non déployé** |

## Déploiement en deux phases

### Préparation

Prérequis : compte AWS dédié, credentials avec permissions adaptées, AWS CLI, Terraform >= 1.5, provider AWS >= 6.24, accès au backend Terraform sécurisé hébergé dans votre datacenter (à configurer). **Aucun backend à distance n'est défini dans ce modèle** : sans configuration supplémentaire, Terraform crée un state local. Ne publiez jamais ce state dans Git.

```bash
cp terraform.tfvars.example terraform.tfvars
terraform fmt -recursive
terraform init
terraform validate
terraform plan -var='enable_app=false'
terraform apply -var='enable_app=false'
```

La première phase crée les fondations (VPC, réseau, NAT, RDS, ECR, ALB, ECS cluster, IAM, audit, alertes), mais **ne démarre aucune tâche ECS**.

### Prérequis applicatifs

1. Construire et pousser une image versionnée dans ECR (workflow manuel fourni ; nécessite un `Dockerfile` à la racine et un rôle OIDC **à configurer**).
2. Si l'application en a besoin, créer l'utilisateur PostgreSQL applicatif et exécuter les migrations **une seule fois** ; ne pas employer l'administrateur RDS depuis ECS.
3. Créer et remplir le secret JSON `{"username":"...","password":"..."}` dans Secrets Manager via un processus sécurisé, puis renseigner son ARN dans `app_db_secret_arn`. Ne jamais stocker de valeur sensible dans Terraform.
4. Vérifier la connexion à la base, les autorisations IAM, les configurations spécifiques à l'application (CORS, callback URLs, API endpoints) et l'existence de l'image ECR.

### Activer le service

```bash
terraform plan -var='enable_app=true' -var='container_image=COMPTE.dkr.ecr.eu-west-3.amazonaws.com/DEPOT:VERSION'
terraform apply -var='enable_app=true' -var='container_image=COMPTE.dkr.ecr.eu-west-3.amazonaws.com/DEPOT:VERSION'
terraform output website_url
```

La tâche ECS consomme au maximum **256 CPU units et 512 MiB** conformément au sujet. Deux tâches souhaitées (min. 2), montée jusqu'à 4 selon CPU **ou** mémoire. Utiliser une image immuable, et mettre à jour le tag Terraform pour chaque nouvelle version.

> Le listener HTTP:80 est **une limite du modèle**. Une mise en production nécessiterait HTTPS avec ACM et redirection HTTP->HTTPS.

## Alertes et audit

Dans `terraform.tfvars`, définir si besoin :

```hcl
alert_email               = "equipe@example.com"
budget_email              = "finance@example.com"
monthly_budget_usd        = 100
cpu_target_percent        = 60
memory_target_percent     = 70
cloudtrail_retention_days = 90
```

Après `apply`, **confirmer l'email SNS**. La messagerie Teams/Slack n'est pas branchée par Terraform : on peut connecter le SNS Topic à Amazon Q Developer in chat applications. `terraform output alerts_sns_topic_arn` fournit le Topic ARN.

CloudTrail journalise les **Management Events** régionaux (lecture et écriture) dans un bucket S3 dédié chiffré SSE-KMS. La collecte des `Data Events` est désactivée pour éviter des coûts supplémentaires. L'intégrité des journaux est vérifiable via les fichiers digest CloudTrail. La validation cryptographique n'est **pas exécutée automatiquement** par le flag `enable_log_file_validation` : elle doit être lancée par un opérateur.

**Gestion du cycle de vie** : S3 conserve les objets (et anciennes versions) selon le délai réglé, par défaut 90 jours. Les versions peuvent subsister un peu plus longtemps selon les règles de S3 Lifecycle. CloudTrail n'est pas une sauvegarde RDS.

Attention : CloudTrail produit des traces des appels API AWS, **pas** les journaux HTTP des visiteurs ni les transactions applicatives. Pour celles-ci, utiliser les logs ECS / ALB selon le besoin.

## FinOps et protections

- NAT **régional** : plus simple pour la résilience, mais facturation par AZ active et par Go traité ; ne pas le présenter comme « un NAT au prix d'un seul ».
- RDS **Multi-AZ** : meilleur comportement en cas de perte d'AZ, mais coût supérieur à Single-AZ et interruptions possibles durant le failover.
- ECR et CloudWatch : rétentions bornées ; budget AWS configurable ; `default_tags` communs.
- CloudTrail : une première copie des Management Events S3 est généralement sans frais CloudTrail, mais S3 et KMS sont facturés. Vérifier qu'un Trail équivalent n'existe pas déjà dans le compte avant l'apply : les duplications peuvent être facturées.
- `cloudtrail.tf` laisse `force_destroy=false` : **Terraform destroy peut échouer tant que le bucket contient des journaux**. C'est volontaire pour ne pas effacer l'audit sans décision explicite.
- `database.tf` utilise `skip_final_snapshot=true` et `deletion_protection=false` pour un lab : **ne pas reprendre ces options en production**.

## Destruction

```bash
terraform plan -destroy -var='enable_app=true' -var='container_image=COMPTE.dkr.ecr.eu-west-3.amazonaws.com/DEPOT:VERSION'
terraform destroy -var='enable_app=true' -var='container_image=COMPTE.dkr.ecr.eu-west-3.amazonaws.com/DEPOT:VERSION'
```

Vérifier identité AWS, region, state et sauvegardes avant destruction. La suppression du bucket CloudTrail non vide peut bloquer cette opération ; suivre la procédure de conservation/suppression approuvée par l'équipe. RDS peut entraîner une perte définitive de données avec les paramètres de démonstration actuels.

## Validation / limites

Le ZIP a été assemblé à partir de la version précédente et revu statiquement. **Aucun `terraform validate` ni `terraform apply` AWS n'a été exécuté ici**. L'application réelle et sa chaîne de migration doivent être adaptées au dépôt source. La disponibilité applicative et le failover doivent être prouvés en conditions de test autorisées, et le DR demeure uniquement documentaire.

Références : [AWS CloudTrail — trails](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/cloudtrail-trails.html), [bucket policy CloudTrail](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/create-s3-bucket-policy-for-cloudtrail.html), [CloudTrail & KMS](https://docs.aws.amazon.com/awscloudtrail/latest/userguide/encrypting-cloudtrail-log-files-with-aws-kms.html).
