terraform {
  required_version = ">= 1.6"

  required_providers {
    # ── LOCAL TARGET: Multipass ─────────────────────────────────────────────
    # To switch to a real cloud, swap this block with:
    #
    #   AWS:
    #     aws = { source = "hashicorp/aws", version = "~> 5.0" }
    #
    #   DigitalOcean:
    #     digitalocean = { source = "digitalocean/digitalocean", version = "~> 2.0" }
    #
    #   GCP:
    #     google = { source = "hashicorp/google", version = "~> 5.0" }
    # ───────────────────────────────────────────────────────────────────────
    multipass = {
      source  = "larstobi/multipass"
      version = "~> 1.4.2"
    }

    # local is used to write the cloud-init file from a variable
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}
