# ─────────────────────────────────────────────────────────────────────────────
# Multi-service Pipeline — Compute provisioning
#
# LOCAL TARGET: Multipass Ubuntu VM (zero cost, runs on your Mac/Linux host).
#
# CLOUD-PORTABLE: To target a real cloud, replace the multipass_instance block
# with one of the commented examples below and adjust outputs.tf accordingly.
# Everything else (Ansible, GitHub Actions) stays the same because they all
# connect over SSH to a plain Ubuntu VM regardless of provider.
# ─────────────────────────────────────────────────────────────────────────────

# Render the cloud-init YAML from the template, injecting the SSH public key.
# The rendered file is local-only (git-ignored).
resource "local_file" "cloud_init" {
  content = templatefile("${path.module}/cloud-init.yml.tpl", {
    ssh_public_key = var.ssh_public_key
  })
  filename        = "${path.module}/cloud-init.yml"
  file_permission = "0600"
}

# ── LOCAL: Multipass VM ───────────────────────────────────────────────────────
resource "multipass_instance" "app_server" {
  depends_on = [local_file.cloud_init]

  name   = var.vm_name          # multipass list → NAME
  image  = var.vm_image         # Ubuntu release (22.04 LTS recommended)
  cpus   = var.vm_cpus          # 2 vCPU
  memory = var.vm_memory        # 2 GB RAM
  disk   = var.vm_disk          # 10 GB disk

  # cloud-init injects the SSH public key so Ansible / CI can authenticate
  cloudinit_file = abspath(local_file.cloud_init.filename)
}

# ─────────────────────────────────────────────────────────────────────────────
# CLOUD EQUIVALENT — AWS EC2
# Replace the multipass_instance block above with:
#
# provider "aws" { region = "us-east-1" }
#
# resource "aws_instance" "app_server" {
#   ami           = "ami-0c02fb55956c7d316"  # Ubuntu 22.04 LTS us-east-1
#   instance_type = "t3.small"               # 2 vCPU, 2 GB RAM
#
#   key_name  = aws_key_pair.deployer.key_name
#   user_data = file("cloud-init.yml.tpl")   # same cloud-init template
#
#   root_block_device {
#     volume_size = 10
#   }
#
#   tags = { Name = var.vm_name }
# }
#
# resource "aws_key_pair" "deployer" {
#   key_name   = "deployer"
#   public_key = var.ssh_public_key
# }
#
# Output: aws_instance.app_server.public_ip
# ─────────────────────────────────────────────────────────────────────────────

# ─────────────────────────────────────────────────────────────────────────────
# CLOUD EQUIVALENT — DigitalOcean Droplet
#
# provider "digitalocean" { token = var.do_token }
#
# resource "digitalocean_droplet" "app_server" {
#   name   = var.vm_name
#   size   = "s-2vcpu-2gb"        # 2 vCPU, 2 GB RAM, $18/mo
#   image  = "ubuntu-22-04-x64"
#   region = "nyc3"
#
#   ssh_keys  = [digitalocean_ssh_key.deployer.id]
#   user_data = file("cloud-init.yml.tpl")
# }
#
# resource "digitalocean_ssh_key" "deployer" {
#   name       = "deployer"
#   public_key = var.ssh_public_key
# }
#
# Output: digitalocean_droplet.app_server.ipv4_address
# ─────────────────────────────────────────────────────────────────────────────
