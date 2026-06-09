#cloud-config
# Injected by Terraform at apply time. The rendered file is written to
# terraform/cloud-init.yml (git-ignored) and passed to Multipass via
# cloudinit_file.
#
# Cloud equivalent: user_data argument on aws_instance / digitalocean_droplet.

users:
  - name: ubuntu
    shell: /bin/bash
    sudo: "ALL=(ALL) NOPASSWD:ALL"
    ssh_authorized_keys:
      - ${ssh_public_key}

package_update: true
packages:
  - rsync
