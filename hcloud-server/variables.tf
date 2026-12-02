variable "name" {
  description = "Server name (also used as hostname)."
  type        = string
}

variable "server_type" {
  description = "Hetzner server type, e.g. cx22."
  type        = string
}

variable "location" {
  description = "Hetzner location, e.g. nbg1, fsn1, hel1."
  type        = string
}

variable "image" {
  description = "OS image. Cloud-init hardening assumes a Debian/Ubuntu (apt) image."
  type        = string
  default     = "ubuntu-24.04"
}

variable "ssh_key_ids" {
  description = "IDs of existing hcloud_ssh_key resources. Keys go to the admin user; root login and passwords are disabled."
  type        = list(string)

  validation {
    condition     = length(var.ssh_key_ids) > 0
    error_message = "At least one SSH key is required."
  }
}

variable "admin_user" {
  description = "Non-root sudo user created by cloud-init."
  type        = string
  default     = "admin"
}

variable "ssh_allowed_cidrs" {
  description = "CIDRs allowed to reach SSH (22/tcp). The internet at large is rejected."
  type        = list(string)

  validation {
    condition     = length(var.ssh_allowed_cidrs) > 0 && alltrue([for c in var.ssh_allowed_cidrs : !contains(["0.0.0.0/0", "::/0"], c)])
    error_message = "Provide at least one CIDR; 0.0.0.0/0 and ::/0 are not allowed for SSH."
  }
}

variable "firewall_rules" {
  description = "Extra inbound rules, e.g. { port = \"443\", protocol = \"tcp\", source_ips = [\"0.0.0.0/0\", \"::/0\"] }."
  type = list(object({
    protocol    = string
    port        = optional(string)
    source_ips  = list(string)
    description = optional(string)
  }))
  default = []
}

variable "ipv4_enabled" {
  description = "Attach a public IPv4 address."
  type        = bool
  default     = true
}

variable "ipv6_enabled" {
  description = "Attach a public IPv6 address."
  type        = bool
  default     = true
}

variable "network_id" {
  description = "Optional private network to attach the server to."
  type        = number
  default     = null
}

variable "private_ip" {
  description = "Optional fixed IP in the private network."
  type        = string
  default     = null
}

variable "backups" {
  description = "Enable Hetzner backups (+20% server price)."
  type        = bool
  default     = false
}

variable "protection" {
  description = "Enable delete and rebuild protection."
  type        = bool
  default     = true
}

variable "labels" {
  description = "Labels applied to the server and firewall."
  type        = map(string)
  default     = {}
}
