data "hcloud_ssh_key" "this" {
  for_each = toset(var.ssh_key_ids)
  id       = each.value
}

resource "hcloud_firewall" "this" {
  name   = var.name
  labels = var.labels

  # Inbound is default-deny; only these rules are allowed in. Outbound stays open.
  rule {
    direction   = "in"
    protocol    = "tcp"
    port        = "22"
    source_ips  = var.ssh_allowed_cidrs
    description = "SSH"
  }

  dynamic "rule" {
    for_each = var.firewall_rules
    content {
      direction   = "in"
      protocol    = rule.value.protocol
      port        = rule.value.port
      source_ips  = rule.value.source_ips
      description = rule.value.description
    }
  }
}

resource "hcloud_server" "this" {
  name               = var.name
  server_type        = var.server_type
  location           = var.location
  image              = var.image
  ssh_keys           = var.ssh_key_ids # also stops Hetzner emailing a root password
  firewall_ids       = [hcloud_firewall.this.id]
  backups            = var.backups
  delete_protection  = var.protection
  rebuild_protection = var.protection
  labels             = var.labels

  user_data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
    hostname    = var.name
    admin_user  = var.admin_user
    public_keys = [for k in data.hcloud_ssh_key.this : trimspace(k.public_key)]
  })

  public_net {
    ipv4_enabled = var.ipv4_enabled
    ipv6_enabled = var.ipv6_enabled
  }

  dynamic "network" {
    for_each = var.network_id == null ? [] : [1]
    content {
      network_id = var.network_id
      ip         = var.private_ip
    }
  }

  lifecycle {
    # Cloud-init only runs on first boot; edits here would force a replace.
    ignore_changes = [user_data, image, ssh_keys]

    precondition {
      condition     = var.ipv4_enabled || var.ipv6_enabled || var.network_id != null
      error_message = "Server needs a public IP or a private network."
    }
  }
}
