# Root config used by .github/workflows/hcloud-server-create.yml.
# Every variable is supplied by the workflow via terraform.tfvars.json.

terraform {
  required_version = ">= 1.7"

  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = ">= 1.45"
    }
  }

  # S3-compatible state (e.g. Hetzner Object Storage). bucket, key and endpoint
  # are passed with -backend-config; credentials via AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY.
  backend "s3" {
    region                      = "us-east-1" # ignored by non-AWS endpoints
    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

provider "hcloud" {} # token from HCLOUD_TOKEN

module "server" {
  source = "../../hcloud-server"

  name              = var.name
  server_type       = var.server_type
  location          = var.location
  image             = var.image
  ssh_key_ids       = var.ssh_key_ids
  admin_user        = var.admin_user
  ssh_allowed_cidrs = var.ssh_allowed_cidrs
  firewall_rules    = var.firewall_rules
  ipv4_enabled      = var.ipv4_enabled
  ipv6_enabled      = var.ipv6_enabled
  network_id        = var.network_id
  private_ip        = var.private_ip
  backups           = var.backups
  protection        = var.protection
  labels            = var.labels
}

output "server_id" {
  value = module.server.id
}

output "ipv4_address" {
  value = module.server.ipv4_address
}

output "ipv6_address" {
  value = module.server.ipv6_address
}

output "private_ip" {
  value = module.server.private_ip
}

output "admin_user" {
  value = module.server.admin_user
}
