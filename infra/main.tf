terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }
}

provider "cloudflare" {
  # The provider will automatically use the
  # CLOUDFLARE_API_TOKEN environment variable.
}

# You need to provide your Cloudflare Account ID.
# Find it in your Cloudflare dashboard homepage on the right-hand side.
variable "cloudflare_account_id" {
  type = string
}

# You need to provide the Zone ID for your domain.
# Find it on the "Overview" page for your domain in the dashboard.
variable "cloudflare_zone_id" {
  type = string
}

# 1. Create a secret for the tunnel. This is used to authenticate the tunnel connection.
resource "random_password" "tunnel_secret" {
  length = 32
  special = false
}
# 2. Create the Cloudflare Tunnel itself, giving it a name.
resource "cloudflare_tunnel" "hello_world_tunnel" {
  account_id = var.cloudflare_account_id
  name       = "hello-world-server"
  secret     = random_password.tunnel_secret.result
}

# 3. Configure the tunnel to point to your local Go server.
resource "cloudflare_tunnel_config" "hello_world_config" {
  account_id = var.cloudflare_account_id
  tunnel_id  = cloudflare_tunnel.hello_world_tunnel.id

  config {
    ingress_rule {
      hostname = "tofu-tunel.lucagelmini.ar" # <-- CHANGE THIS to your desired subdomain
      service  = "http://localhost:8080"
    }

    ingress_rule {
      service = "http_status:404"
    }
  }
}

# 4. Create a DNS record to point the public hostname to your tunnel.
resource "cloudflare_record" "hello_world_dns" {
  zone_id = var.cloudflare_zone_id
  name    = "tofu-tunel" # <-- This must match the first part of your hostname above
  value   = cloudflare_tunnel.hello_world_tunnel.cname
  type    = "CNAME"
  proxied = true
}

output "tunnel_id" {
  description = "The ID of the created tunnel."
  value       = cloudflare_tunnel.hello_world_tunnel.id
}

output "tunnel_credentials_content" {
  description = "The content for the tunnel's JSON credentials file."
  value = jsonencode({
    "AccountTag"   = var.cloudflare_account_id,
    "TunnelID"     = cloudflare_tunnel.hello_world_tunnel.id,
    "TunnelSecret" = base64encode(random_password.tunnel_secret.result)
  })
  sensitive = true
}

output "tunnel_token" {
  description = "The token for running the tunnel."
  value       = cloudflare_tunnel.hello_world_tunnel.tunnel_token
  sensitive   = true
}