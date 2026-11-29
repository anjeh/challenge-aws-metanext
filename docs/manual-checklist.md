# Checklist manuelle avant la soutenance

- [ ] `terraform fmt -check -recursive` et `terraform validate` réussis.
- [ ] Bon compte AWS et bonne région `eu-west-3`.
- [ ] `enable_app=false` pour le premier apply ; image ECR, DB et secrets prêts avant `enable_app=true`.
- [ ] Deux tâches ECS running/healthy, subnets privés sur deux AZ.
- [ ] RDS Multi-AZ et base non publique vérifiées.
- [ ] NAT régional et routes par subnets vérifiés.
- [ ] CloudTrail actif, fichiers S3 présents, versioning, chiffrement KMS et validation d'intégrité activés.
- [ ] SNS email confirmé ; test d'une alarme en environnement autorisé.
- [ ] Budget et coût NAT/RDS vérifiés sur AWS Cost Explorer.
- [ ] Schéma draw.io avec icônes officielles AWS et URL du site fonctionnel.
- [ ] DR présenté comme documentation uniquement, non testé et non déployé.
- [ ] Limites expliquées : HTTP, coûts multi-AZ, state à héberger, restauration RDS non testée.
