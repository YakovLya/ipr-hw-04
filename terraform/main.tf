terraform {
  required_providers {
    yandex = {
      source = "yandex-cloud/yandex"
    }
  }
}

provider "yandex" {}

locals {
  network_id = "enpa0ce7p4vlpkuslv5e"
  subnet_id  = "e9bsrmv85vqfvvs2r66b"
  zone       = "ru-central1-a"
  subnet_cidr = "10.42.0.0/24"
  test_vm_ip  = "10.42.0.25"
}

data "yandex_compute_image" "ubuntu" {
  family = "ubuntu-2404-lts"
}
