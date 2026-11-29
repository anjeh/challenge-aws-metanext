# Support oral — TAL Craftsmen

**AWS CloudCraft Challenge — Architecture Terraform**  
**Présentation indicative : 6 à 8 minutes**  
**Région autorisée : eu-west-3 (Paris), deux Availability Zones**

## 1. Notre objectif — 30 secondes

> Nous avons conçu une architecture web à trois niveaux, entièrement déclarée dans Terraform : un ALB public, des conteneurs ECS Fargate dans des subnets privés et une base PostgreSQL RDS isolée du réseau public. Notre objectif est de démontrer les six piliers du Well-Architected Framework tout en maîtrisant les coûts d'un environnement de challenge.

**À montrer** : schéma draw.io avec les icônes AWS officielles. Ce document est un script, **pas** le schéma draw.io final.

## 2. Résilience : le point fort — 90 secondes

- **Deux Availability Zones** (`eu-west-3a`, `eu-west-3b`) : subnets publics pour l'ALB et privés pour ECS et RDS.
- **Application Load Balancer multi-AZ** : distribue le trafic et utilise des **health checks** pour ne cibler que les instances saines.
- **ECS Fargate** : deux tâches souhaitées (base de disponibilité) et **Auto Scaling jusqu'à quatre tâches**. Deux politiques de **Target Tracking** : 60 % CPU et 70 % mémoire. Une pression sur l'une ou l'autre métrique peut entraîner un scale-out.
- **RDS PostgreSQL Multi-AZ** : réplique standby dans une autre AZ avec failover géré par AWS ; subnet group DB privé sans sortie Internet.
- **Regional NAT Gateway** : sortie Internet des tâches ECS sans IP publique, avec traitement régional réparti entre les AZ concernées, plutôt qu'un NAT zonal unique constituant un point de dépendance.

**Nuance à annoncer** : la résilience n'est pas une disponibilité sans coupure. Failover RDS et replanification ECS prennent du temps. Le NAT régional n'est **pas** au coût d'un seul NAT zonal ; la facturation suit les AZ actives.

**Question probable** : « Pourquoi deux tâches ? »  
**Réponse** : « Le service fonctionne dans deux AZ, et l'ALB peut isoler une tâche défectueuse. Nous montrons la continuité d'une partie du trafic pendant le remplacement des tâches, sous réserve d'une répartition effective et de tests. »

## 3. Sécurité et protection des données — 75 secondes

- **Segmentation réseau** : ALB public → security group ECS → security group RDS ; aucun accès direct d'Internet à ECS ou RDS.
- **IAM / moindre privilège** : rôle d'exécution ECS dédié ; l'application n'utilise pas le secret de l'administrateur RDS.
- **Secrets Manager** : mot de passe maître RDS géré par AWS ; credentials de l'utilisateur applicatif injectés seulement si un secret distinct est fourni. Les valeurs sont gérées hors Terraform.
- **Chiffrement au repos** : RDS encrypted, ECR encrypted ; S3 CloudTrail chiffré avec clé **KMS customer managed** et rotation activée.
- **CloudTrail** : traces d'actions d'administration AWS (qui a fait quoi/quand), centralisées dans un bucket S3 privé avec versioning, rétention et **log file integrity validation** activée.

**Limite importante** : actuellement l'ALB répond en HTTP. Nous présentons **HTTPS + ACM** comme une amélioration à finaliser, et ne prétendons pas que le trafic public est déjà chiffré.

## 4. Cycle de vie, automatisation et alertes — 60 secondes

- **Infrastructure as Code** : toute la fondation est déclarée en Terraform et versionnée dans Git.
- **Déploiement en deux phases** : `enable_app=false` crée le socle sans lancer ECS ; ensuite image ECR, secrets et DB migrations ; enfin `enable_app=true` lance les services.
- **ECR** : tags immuables, scanning lors du push, conservation des dernières images ; workflow GitHub Actions de build **manuel**, avec OIDC à configurer.
- **ECS deployment circuit breaker** : rollback prévu en cas d'échec de nouvelle révision de déploiement, si une révision fonctionnelle existe.
- **Monitoring** : CloudWatch CPU >85 %, mémoire >85 %, cibles ALB non saines, espace libre RDS <2 GiB ; les alertes sont envoyées vers **SNS puis email**, avec Teams/Slack possible en extension.

**Limite** : le pipeline fourni ne lance pas `terraform apply`, car le state est supposé hébergé dans notre datacenter. La chaîne CI/CD complète et le rollback effectif doivent être démontrés séparément.

## 5. Gouvernance, coûts et durabilité — 60 secondes

- Tags communs (`Project`, `Team`, `Environment`, `CostCenter`) pour identifier les ressources.
- **AWS Budget** optionnel avec notification à 80 % du montant mensuel paramétré.
- Logs ECS retenus 7 jours ; CloudTrail en S3 environ 90 jours ; ECR conserve seulement les 10 images les plus récentes.
- Nous **n'avons pas ajouté EFS, EKS, VPC Endpoints ou CloudFront**, car ils ne sont pas nécessaires à cette première version.
- Compromis assumé : NAT régional et RDS Multi-AZ coûtent plus cher qu'un déploiement minimal, mais répondent mieux aux exigences de résilience.

**À ne pas affirmer** : l'architecture n'est pas la moins chère absolument ; elle est optimisée **pour le barème et la résilience**, avec coûts supplémentaires clairement justifiés.

## 6. Disaster Recovery (DR) — 40 secondes

> Le challenge impose une seule région. Nous n'avons donc déployé **aucune ressource de DR** dans une seconde région. Nous documentons une stratégie de **Cold DR / Backup and Restore** : copie préalable de snapshots RDS chiffrés vers une autre région, reconstruction manuelle du réseau et des conteneurs via un Terraform distinct, publication de l'image en ECR, réinjection des secrets et bascule DNS manuelle.

Le **RPO** dépendrait de la fréquence des snapshots effectivement copiés ; le **RTO** dépendrait des durées de restauration et de mise en service. Les deux valeurs sont **inconnues car non testées**. Le stockage cross-region n'existe pas dans cette v1.

## 7. Conclusion — 20 secondes

> TAL Craftsmen démontre une architecture reproductible, cloisonnée et évolutive, avec des compromis explicites entre coût, sécurité et résilience. Notre principal choix est d'investir dans les mécanismes multi-AZ réellement évalués, sans ajouter des services superflus. Les limites — HTTPS, DR non testé, validation opérationnelle — sont identifiées plutôt que masquées.

## Mini FAQ : questions du jury

**Pourquoi Regional NAT ?**  
Pour éviter la dépendance à un seul NAT zonal ; au prix d'une capacité et d'une facturation par AZ active.

**Pourquoi Multi-AZ sur RDS ?**  
Une base Single-AZ resterait le point de défaillance de l'application. Multi-AZ protège contre la défaillance d'AZ, pas contre une perte de région.

**Quelle différence entre CloudWatch et CloudTrail ?**  
CloudWatch surveille métriques, logs et alarmes d'exploitation ; CloudTrail fournit une piste d'audit des appels API et changements d'administration AWS.

**Une hausse de mémoire ajoute-t-elle de la RAM au conteneur ?**  
Non : elle peut augmenter le nombre de tâches jusqu'à 4 ; chaque tâche reste à 512 MiB, comme le challenge l'impose.

**Pourquoi pas d'EFS ?**  
L'application proposée n'utilise pas de stockage partagé entre conteneurs. Les données persistantes prévues sont dans RDS ; ajouter EFS complexifierait et renchérirait l'ensemble.

**Comment sait-on que le déploiement est réellement résilient ?**  
Il faut un test de panne de tâche et d'AZ, observer l'ALB, ECS et les métriques RDS. La configuration seule n'est pas une preuve d'exécution d'un test.

**Pourquoi un S3 pour CloudTrail alors qu'on évite S3 pour les snapshots RDS ?**  
Il s'agit de deux usages distincts : S3 conserve les journaux d'audit CloudTrail ; les sauvegardes RDS restent des snapshots natifs RDS. Un export de snapshot en fichiers S3 n'est pas une restauration RDS native.
