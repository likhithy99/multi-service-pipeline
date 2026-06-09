variable "vm_name" {
  description = "Name for the Multipass instance (must be lowercase, no spaces)"
  type        = string
  default     = "app-server"
  # Cloud equivalent: resource name tag (AWS) / droplet name (DO)
}

variable "vm_image" {
  description = "Ubuntu LTS image. Multipass uses 'lts', '22.04', '24.04', etc."
  type        = string
  default     = "22.04"
  # Cloud equivalent: ami-xxxx (AWS) / image slug (DO) / project image family (GCP)
}

variable "vm_cpus" {
  description = "Number of virtual CPUs"
  type        = number
  default     = 2
  # Cloud equivalent: part of instance_type (AWS: t3.small=2vCPU) / size slug (DO: s-2vcpu-2gb)
}

variable "vm_memory" {
  description = "RAM to allocate. Multipass accepts '<N>G' or '<N>M'"
  type        = string
  default     = "2G"
  # Cloud equivalent: also part of instance_type / size slug on most providers
}

variable "vm_disk" {
  description = "Root disk size. Multipass accepts '<N>G'"
  type        = string
  default     = "10G"
  # Cloud equivalent: aws_instance root_block_device volume_size / DO disk_size
}

variable "ssh_public_key" {
  description = <<-EOT
    Ed25519 or RSA public key injected via cloud-init so Ansible and GitHub
    Actions CI/CD can reach the VM over SSH.

    Generate with:
      ssh-keygen -t ed25519 -f ~/.ssh/multipass_key -N ""

    Pass the public-key contents here — NOT the file path.
    Set via terraform.tfvars (see terraform.tfvars.example) or:
      export TF_VAR_ssh_public_key="$(cat ~/.ssh/multipass_key.pub)"
  EOT
  type      = string
  sensitive = true
}
