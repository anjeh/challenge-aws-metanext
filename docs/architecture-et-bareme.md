# Architecture et barème du jury

Source : présentation officielle Metanext du 02/11/2026, notamment diapositives 7–13. Livrables annoncés : schéma draw.io, URL du site déployé, document court de justification ; date limite : **30 novembre 2026 à 18 h**.

| Axe | Poids | Réponse dans le Terraform | Preuve / réserve |
|---|---:|---|---|
| Architecture & Résilience | 30 % | VPC, 2 AZ, subnets séparés, ALB, 2 tâches ECS, Auto Scaling CPU/RAM, RDS Multi-AZ, NAT régional | Tests de failover encore à réaliser |
| Sécurité & Données | 30 % | Security Groups, RDS privé, IAM, Secrets Manager, chiffrement RDS/ECR, clé KMS CloudTrail | HTTP à remplacer par HTTPS ; KMS ne couvre pas tous les logs |
| Cycle de vie & Automatisation | 20 % | Terraform, ECR immuable, GitHub Actions de validation/build, ECS circuit breaker, monitoring | Aucun `terraform apply` en CI, rollback non prouvé |
| Gouvernance & FinOps | 10 % | CloudTrail + S3, tagging, SNS, CloudWatch, AWS Budget, lifecycle | Vérifier les coûts réels et l'absence de trails doublons |
| Présentation et justification | 10 % | README et script de soutenance français, décisions et arbitrages expliqués | Dessiner le schéma draw.io AWS final |

## Respect des contraintes

- Région primaire **eu-west-3** exclusivement ; deux AZ (`a` et `b`).
- ECS Fargate : **0,25 vCPU / 512 MiB par tâche**.
- Services EC2 applicatifs non nécessaires ; limite `t3.medium` des EC2 non applicable aux tâches Fargate.
- Pas de VPC Endpoint obligatoire ; NAT régional permet les sorties ECR/CloudWatch via Internet, mais la facturation réseau doit être surveillée.
- DR interrégional **documentation seulement** (aucun déploiement hors Paris).

## Bilan des six piliers

1. **Operational Excellence** : GitHub Actions, Terraform, alarmes, runbook.
2. **Security** : SG, IAM, Secrets Manager, CloudTrail, chiffrement.
3. **Reliability** : ALB et ECS multi-AZ, RDS Multi-AZ, NAT régional.
4. **Performance Efficiency** : ECS Auto Scaling CPU et mémoire.
5. **Cost Optimization** : budgets, tags, rétentions, services évités.
6. **Sustainability** : Fargate et limitation de la capacité maximale ; bénéfices à quantifier avec des métriques d'utilisation.

Le barème récompense la **démonstration** ; il ne suffit pas d'énumérer les ressources. Préparer captures d'écran ALB healthy targets, CloudWatch, sorties Terraform et logs CloudTrail.
