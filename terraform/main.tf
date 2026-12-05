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

resource "yandex_vpc_security_group" "balancer" {
  name       = "ipr-alb-sg"
  network_id = local.network_id

  ingress {
    protocol       = "TCP"
    port           = 80
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol          = "TCP"
    port              = 30080
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    protocol       = "TCP"
    port           = 8080
    v4_cidr_blocks = [local.subnet_cidr]
  }
}

resource "yandex_vpc_security_group" "backend" {
  name       = "ipr-backend-sg"
  network_id = local.network_id

  egress {
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol          = "TCP"
    port              = 8080
    security_group_id = yandex_vpc_security_group.balancer.id
  }

  ingress {
    protocol       = "TCP"
    port           = 22
    v4_cidr_blocks = ["${local.test_vm_ip}/32"]
  }
}

resource "yandex_vpc_gateway" "backend_nat" {
  name = "ipr-backend-nat"
  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "backend" {
  name       = "ipr-backend-routes"
  network_id = local.network_id

  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.backend_nat.id
  }
}

resource "yandex_compute_instance" "backend" {
  for_each    = toset(["vm-1", "vm-2"])
  name        = "ipr-${each.key}"
  zone        = local.zone
  platform_id = "standard-v3"

  resources {
    cores         = 2
    memory        = 2
    core_fraction = 20
  }

  boot_disk {
    initialize_params {
      image_id = data.yandex_compute_image.ubuntu.id
      type     = "network-hdd"
      size     = 10
    }
  }

  network_interface {
    subnet_id          = local.subnet_id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.backend.id]
  }

  metadata = {
    user-data = <<-CLOUD
      #cloud-config
      users:
        - name: hwadmin
          shell: /bin/bash
          sudo: "ALL=(ALL) NOPASSWD:ALL"
          ssh_authorized_keys:
            - ${jsonencode(trimspace(file("${path.module}/backend.pub")))}

      package_update: true
      packages:
        - docker.io

      runcmd:
        - [systemctl, enable, --now, docker]
        - >
          docker run -d --restart unless-stopped --name ipr-web
          --hostname ${each.key} -p 8080:8080
          -e QUEUE_URL=http://127.0.0.1:9/unused -e RESULT_BUCKET=unused
          -e SQS_ENDPOINT_URL=http://127.0.0.1:9 -e S3_ENDPOINT_URL=http://127.0.0.1:9
          cr.yandex/crpnt321eg8cp4nfqpo0/cloud-hw4-api@sha256:415bab98267a82293faceed9370f62f8012835492c1d4a2a21517514b166e9ab
    CLOUD
  }
}

resource "yandex_alb_target_group" "web" {
  name = "ipr-targets"

  dynamic "target" {
    for_each = yandex_compute_instance.backend
    content {
      subnet_id  = local.subnet_id
      ip_address = target.value.network_interface[0].ip_address
    }
  }
}

resource "yandex_alb_backend_group" "web" {
  name = "ipr-backends"

  http_backend {
    name             = "web"
    port             = 8080
    weight           = 1
    target_group_ids = [yandex_alb_target_group.web.id]

    load_balancing_config {
      mode            = "ROUND_ROBIN"
      panic_threshold = 0
    }

    healthcheck {
      interval = "5s"
      timeout  = "2s"

      http_healthcheck {
        path = "/health"
      }
    }
  }
}

resource "yandex_alb_http_router" "web" {
  name = "ipr-router"
}

resource "yandex_alb_virtual_host" "web" {
  name           = "ipr-host"
  http_router_id = yandex_alb_http_router.web.id

  route {
    name = "web"

    http_route {
      http_route_action {
        backend_group_id = yandex_alb_backend_group.web.id
      }
    }
  }
}

resource "yandex_alb_load_balancer" "web" {
  name               = "ipr-alb"
  network_id         = local.network_id
  security_group_ids = [yandex_vpc_security_group.balancer.id]

  allocation_policy {
    location {
      zone_id   = local.zone
      subnet_id = local.subnet_id
    }
  }

  listener {
    name = "http"

    endpoint {
      ports = [80]

      address {
        external_ipv4_address {}
      }
    }

    http {
      handler {
        http_router_id = yandex_alb_http_router.web.id
      }
    }
  }
}

output "alb_url" {
  value = "http://${yandex_alb_load_balancer.web.listener[0].endpoint[0].address[0].external_ipv4_address[0].address}"
}

output "backend_ips" {
  value = {
    for name, vm in yandex_compute_instance.backend :
    name => vm.network_interface[0].ip_address
  }
}
