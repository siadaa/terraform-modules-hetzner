# Descriptions live in ../../hcloud-server/variables.tf; these only pass values through.

variable "name" {
  type = string
}

variable "server_type" {
  type = string

  validation {
    condition     = contains(["cx22", "cx32"], var.server_type)
    error_message = "server_type must be cx22 or cx32."
  }
}

variable "location" {
  type = string
}

variable "image" {
  type = string
}

variable "ssh_key_ids" {
  type = list(string)
}

variable "admin_user" {
  type = string
}

variable "ssh_allowed_cidrs" {
  type = list(string)
}

variable "firewall_rules" {
  type = list(object({
    protocol    = string
    port        = optional(string)
    source_ips  = list(string)
    description = optional(string)
  }))
}

variable "ipv4_enabled" {
  type = bool
}

variable "ipv6_enabled" {
  type = bool
}

variable "network_id" {
  type    = number
  default = null
}

variable "private_ip" {
  type    = string
  default = null
}

variable "backups" {
  type = bool
}

variable "protection" {
  type = bool
}

variable "labels" {
  type = map(string)
}
