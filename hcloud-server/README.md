# hcloud-server

Terraform module for a Hetzner Cloud server with security hardening turned on by default. It creates the server, puts it behind a firewall that blocks inbound traffic by default, and uses cloud-init on first boot to lock down SSH, enable automatic security updates and apply kernel hardening.

## What it deploys

| Resource | Purpose |
|---|---|
| `hcloud_firewall.this` | Blocks all inbound traffic except SSH from `ssh_allowed_cidrs` and any extra `firewall_rules`. Outbound traffic is allowed. |
| `hcloud_server.this` | The server, with the firewall attached, SSH keys injected, delete/rebuild protection on and the hardening cloud-init in `user_data`. Optionally attached to a private network. |
| `data.hcloud_ssh_key.this` | Looks up the public keys for `ssh_key_ids` so cloud-init can install them for the admin user. Creates nothing. |

The module does not create SSH keys, networks, volumes, floating IPs or DNS records. Pass those in, or manage them alongside the module.

## Hardening

### Network (Hetzner firewall)
- All inbound traffic is blocked unless a rule allows it.
- SSH (22/tcp) is open only to `ssh_allowed_cidrs`. A validation check rejects `0.0.0.0/0` and `::/0`, and at least one CIDR is required.
- Other ports are opened explicitly through `firewall_rules`.

### Access
- **Key-only login:** passing `ssh_keys` at creation stops Hetzner from setting and emailing a root password.
- **No root:** cloud-init creates a non-root sudo user (`admin_user`), adds your keys to it, disables root login and deletes root's `authorized_keys`.
- **sshd** is configured in `/etc/ssh/sshd_config.d/00-hardening.conf`. The `00-` prefix makes it override cloud-init's own `50-` file.

  | Setting | Value |
  |---|---|
  | `PermitRootLogin` | `no` |
  | `PasswordAuthentication` / `KbdInteractiveAuthentication` | `no` |
  | `AuthenticationMethods` | `publickey` |
  | `AllowUsers` | `admin_user` only |
  | `X11Forwarding` / `AllowAgentForwarding` | `no` |
  | `MaxAuthTries` | `3` |
  | `LoginGraceTime` | `30` |
  | `ClientAliveInterval` / `ClientAliveCountMax` | `300` / `2` (idle sessions drop after about 10 minutes) |

- **fail2ban** is installed and enabled. Its default Debian/Ubuntu `sshd` jail bans IPs that keep failing to log in.

### OS
- On first boot, the package lists are refreshed and all installed packages are upgraded.
- **unattended-upgrades** installs security updates daily.
- **Kernel/network sysctls** (`/etc/sysctl.d/99-hardening.conf`):
  - Reverse-path filtering on, and ICMP redirects and source routing ignored (IPv4 and IPv6)
  - Martian packets logged, SYN cookies on, broadcast pings ignored
  - `kptr_restrict=2` and `dmesg_restrict=1`, which hide kernel addresses and logs from unprivileged users
  - Unprivileged BPF disabled, and `ptrace` limited to parent processes
  - Hardlink and symlink protection on

### Platform
- Delete and rebuild protection are on by default (`protection = true`), so the server can't be destroyed or reimaged by accident in the console or API. Set `protection = false` before running `terraform destroy`.
- Hetzner backups are optional (`backups`). They add 20% to the server price.

## Usage

```hcl
resource "hcloud_ssh_key" "me" {
  name       = "me"
  public_key = file("~/.ssh/id_ed25519.pub")
}

module "web" {
  source = "git::ssh://git@github.com/<org>/terraform-modules-hetzner.git//hcloud-server?ref=<tag>"

  name              = "web-1"
  server_type       = "cx22"
  location          = "nbg1"
  ssh_key_ids       = [hcloud_ssh_key.me.id]
  ssh_allowed_cidrs = ["203.0.113.10/32"]

  firewall_rules = [
    { protocol = "tcp", port = "80", source_ips = ["0.0.0.0/0", "::/0"], description = "HTTP" },
    { protocol = "tcp", port = "443", source_ips = ["0.0.0.0/0", "::/0"], description = "HTTPS" },
  ]

  labels = { env = "prod", role = "web" }
}
```

Log in with:

```bash
ssh admin@<module.web.ipv4_address>
```

### Private-only server

```hcl
module "db" {
  source = "..."

  name              = "db-1"
  server_type       = "cx32"
  location          = "nbg1"
  ssh_key_ids       = [hcloud_ssh_key.me.id]
  ssh_allowed_cidrs = ["10.0.0.0/16"]

  ipv4_enabled = false
  ipv6_enabled = false
  network_id   = hcloud_network.main.id
  private_ip   = "10.0.1.10"
}
```

The private network's subnet must exist before the server is created, so add `depends_on = [hcloud_network_subnet.<name>]` to the module call. A server with no public IP also has no internet access for package installs unless you route it through a NAT gateway, so the first-boot upgrade and package installs will fail without one.

## Server sizing

Hetzner has no separate CPU or memory settings. `server_type` sets vCPUs, RAM and disk together. Rough guide to the shared x86 line:

| Type | vCPU | RAM | Disk |
|---|---|---|---|
| `cx22` | 2 | 4 GB | 40 GB |
| `cx32` | 4 | 8 GB | 80 GB |
| `cx42` | 8 | 16 GB | 160 GB |
| `cx52` | 16 | 32 GB | 320 GB |

Hetzner also has AMD (`cpx*`), Arm (`cax*`) and dedicated-vCPU (`ccx*`) types. Names and availability change over time and vary by location, so check `hcloud server-type list` before choosing.

- The hardening works on any type, including the smallest. Size for your workload.
- Changing `server_type` resizes in place: the server powers off briefly, and once the disk has grown you can't downsize.
- Arm types work with the default `ubuntu-24.04` image, but your software has to support arm64.

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | `string` | required | Server name. Also used for the hostname and the firewall name. |
| `server_type` | `string` | required | Hetzner server type, e.g. `cx22`. |
| `location` | `string` | required | Hetzner location, e.g. `nbg1`, `fsn1`, `hel1`. |
| `ssh_key_ids` | `list(string)` | required | IDs of existing `hcloud_ssh_key` resources. At least one is required. |
| `ssh_allowed_cidrs` | `list(string)` | required | CIDRs allowed to reach SSH. `0.0.0.0/0` and `::/0` are rejected. |
| `image` | `string` | `"ubuntu-24.04"` | OS image. Must be Debian or Ubuntu (see Requirements). |
| `admin_user` | `string` | `"admin"` | Non-root sudo user created by cloud-init. |
| `firewall_rules` | `list(object)` | `[]` | Extra inbound rules: `protocol`, `source_ips`, optional `port` and `description`. |
| `ipv4_enabled` | `bool` | `true` | Attach a public IPv4 address. |
| `ipv6_enabled` | `bool` | `true` | Attach a public IPv6 address. |
| `network_id` | `number` | `null` | Private network to attach the server to. |
| `private_ip` | `string` | `null` | Fixed IP in the private network. If unset, Hetzner assigns one. |
| `backups` | `bool` | `false` | Enable Hetzner backups. |
| `protection` | `bool` | `true` | Delete and rebuild protection. |
| `labels` | `map(string)` | `{}` | Labels for the server and firewall. |

The module refuses to plan if `ipv4_enabled`, `ipv6_enabled` and `network_id` are all off, because the server would be unreachable.

## Outputs

| Name | Description |
|---|---|
| `id` | Server ID |
| `ipv4_address` | Public IPv4 address. Empty if IPv4 is disabled. |
| `ipv6_address` | Public IPv6 address. Empty if IPv6 is disabled. |
| `private_ip` | IP in the private network, or `null` |
| `firewall_id` | ID of the firewall, so you can attach it to other servers or add label selectors |
| `admin_user` | Username to SSH in with |

## Requirements

| Name | Version |
|---|---|
| Terraform | >= 1.7 |
| `hetznercloud/hcloud` | >= 1.45 |

- **Debian/Ubuntu images only.** The cloud-init uses apt, `sudo` and Debian's fail2ban defaults.
- Provider authentication is handled by the caller, usually through the `HCLOUD_TOKEN` environment variable.

## Things to know

- **Cloud-init only runs on first boot.** The module ignores later changes to `user_data`, `image` and `ssh_keys` instead of replacing the server. To rotate keys or change hardening on a running server, use config management. To reapply from scratch, rebuild the server: set `protection = false`, then `terraform apply -replace=module.<name>.hcloud_server.this`.
- **Rotating keys:** changing `ssh_key_ids` has no effect on an existing server, because of the point above.
- **Lockout risk:** only `admin_user` can log in over SSH. If you lose its keys, recover through the Hetzner console (rescue system).
- **Passwordless sudo:** `admin_user` has `NOPASSWD` sudo, since it has no password. Anyone holding its SSH key effectively has root.
- **Firewall applies to public interfaces only.** Hetzner firewalls don't filter private-network traffic, so private-network traffic is not covered by these rules. Use a host firewall if you need to filter it.

## Not included

Deliberately left out. Add them if you need them:
- Host firewall (ufw/nftables). The Hetzner firewall covers public traffic.
- auditd or CIS benchmark rules.
- Volumes, floating IPs, placement groups and DNS.
- Monitoring or log-shipping agents.
