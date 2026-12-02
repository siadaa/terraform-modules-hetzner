output "id" {
  value = hcloud_server.this.id
}

output "ipv4_address" {
  value = hcloud_server.this.ipv4_address
}

output "ipv6_address" {
  value = hcloud_server.this.ipv6_address
}

output "private_ip" {
  value = var.network_id == null ? null : one(hcloud_server.this.network[*].ip)
}

output "firewall_id" {
  value = hcloud_firewall.this.id
}

output "admin_user" {
  value = var.admin_user
}
