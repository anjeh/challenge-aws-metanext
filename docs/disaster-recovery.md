# Disaster Recovery (DR) — conception uniquement

**Aucune infrastructure ni pipeline de DR interrégional n'est appliqué dans la v1.** Cela respecte la restriction à `eu-west-3` du challenge.

## Stratégie future : Cold DR / Backup and Restore manuel

- **Base de données stateful** : sauvegardes natives RDS ; lorsqu'une deuxième région est autorisée, copier périodiquement des snapshots chiffrés dans la région de secours **avant toute panne**.
- **KMS** : créer une clé de destination compatible avec la copie de snapshots avant le premier transfert ; inutile de reproduire la même clé multi-région si une clé régionale suffit.
- **Terraform** : configuration de secours et state distincts, accessibles depuis le datacenter indépendant du primaire ; reconstruire VPC, NAT, ALB, ECS et RDS à partir du snapshot déjà présent dans la région DR.
- **Images** : workflow ECR distinct, paramétrable sur la région de secours ; il faut que l'image soit disponible au moment de la restauration.
- **Secrets** : Terraform crée les conteneurs de secrets, les valeurs sont renseignées par un opérateur en procédure contrôlée, sans les introduire dans le state ; ne pas supposer que le secret RDS master identique fonctionne après restauration.
- **Configuration applicative** : `DB_HOST` fourni par Terraform ; variables non sensibles (CORS, endpoints API, callback URL) ajustées à la région ; secrets injectés par Secrets Manager.
- **DNS** : bascule manuelle des records/alias vers le nouvel ALB après tests ; prévoir TTL et possibilité de retour arrière.

## Hypothèses et limites

**RPO** : dépend de la dernière copie **disponible hors de la région sinistrée**. Sans copie préparée, une panne régionale peut rendre la restauration impossible.

**RTO** : inclut l'approvisionnement réseau, le restore RDS, la disponibilité ECR, la mise en place des secrets, les migrations applicatives et la bascule DNS. Il n'est **pas mesuré**.

Le DR documenté n'est pas une garantie de reprise ; il faudrait une réplication régulière, un runbook exécuté et des tests avec approbation. Le stockage S3 n'est pas globalement immunisé contre les incidents régionaux ; les snapshots RDS copiés interrégion restent la méthode native la plus simple pour cette stratégie.
