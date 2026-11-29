variable "aws_region" {
  description = "Région autorisée pour le challenge"
  type        = string
  default     = "eu-west-3"
  validation {
    condition     = var.aws_region == "eu-west-3"
    error_message = "CloudCraft challenge deployments are limited to eu-west-3."
  }
}
variable "project_name" {
  description = "Préfixe de nommage des ressources AWS"
  type        = string
  default     = "cloudcraft"
}
variable "container_image" {
  description = "Image publique ou URI ECR ; remplacer la démonstration Nginx par votre application."
  type        = string
  default     = "public.ecr.aws/docker/library/nginx:stable-alpine"
}
variable "container_port" {
  description = "Port HTTP exposé par le conteneur"
  type        = number
  default     = 80
}
variable "db_name" {
  type    = string
  default = "appdb"
}
variable "db_username" {
  type    = string
  default = "appadmin"
}
variable "desired_count" {
  type    = number
  default = 2
}

variable "db_multi_az" {
  description = "Active un RDS standby dans une autre AZ ; plus coûteux mais recommandé pour la résilience."
  type        = bool
  default     = true
}
variable "max_tasks" {
  description = "Nombre maximal de tâches ECS en Auto Scaling"
  type        = number
  default     = 4
}
variable "budget_email" {
  description = "Email pour les alertes AWS Budget ; vide pour désactiver."
  type        = string
  default     = ""
}
variable "monthly_budget_usd" {
  description = "Budget mensuel AWS en USD"
  type        = number
  default     = 100
}

variable "app_db_secret_arn" {
  description = "ARN du secret applicatif Secrets Manager (JSON username/password). Vide : aucune injection ; ne pas utiliser l’administrateur RDS."
  type        = string
  default     = ""
}

variable "enable_app" {
  description = "Phase 1 (false) : socle sans tâches ECS. Phase 2 (true) : démarrer ECS après préparation image, schéma SQL et secrets."
  type        = bool
  default     = false
}

variable "cpu_target_percent" {
  description = "Cible CPU moyenne ECS en pourcentage pour Target Tracking"
  type        = number
  default     = 60
  validation {
    condition     = var.cpu_target_percent > 0 && var.cpu_target_percent <= 100
    error_message = "cpu_target_percent must be between 0 (exclusive) and 100."
  }
}

variable "memory_target_percent" {
  description = "Cible mémoire moyenne ECS en pourcentage pour Target Tracking"
  type        = number
  default     = 70
  validation {
    condition     = var.memory_target_percent > 0 && var.memory_target_percent <= 100
    error_message = "memory_target_percent must be between 0 (exclusive) and 100."
  }
}

variable "alert_email" {
  description = "Email optionnel pour les alarmes CloudWatch via SNS ; confirmer la souscription reçue."
  type        = string
  default     = ""
}

variable "rds_low_storage_bytes" {
  description = "Alerte si l’espace libre RDS descend sous cette valeur en octets (2 Gio par défaut)."
  type        = number
  default     = 2147483648
}

variable "cloudtrail_retention_days" {
  description = "Durée de conservation des journaux CloudTrail dans S3, en jours."
  type        = number
  default     = 90
  validation {
    condition     = var.cloudtrail_retention_days >= 30
    error_message = "Prévoir au moins 30 jours de conservation."
  }
}
