output "vm_name" {
  description = "Multipass instance name"
  value       = multipass_instance.app_server.name
}

output "vm_ip" {
  description = <<-EOT
    Primary IPv4 address of the VM.
    Use this value to:
      1. Update ansible/inventory/hosts.yml (ansible_host)
      2. Set the SERVER_HOST GitHub Actions secret

    If empty after apply, the VM is still acquiring a DHCP lease — run:
      terraform refresh
  EOT
  # larstobi/multipass v1.4.x returns ipv4 as a plain string (not a list)
  value = multipass_instance.app_server.ipv4

  # Cloud equivalent:
  #   AWS:          aws_instance.app_server.public_ip
  #   DigitalOcean: digitalocean_droplet.app_server.ipv4_address
  #   GCP:          google_compute_instance.app_server.network_interface[0].access_config[0].nat_ip
}
