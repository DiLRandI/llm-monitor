# LLM Monitor

A local Prometheus and Grafana monitoring stack for tracking host CPU, system temperatures, and NVIDIA GPU metrics while running LLM workloads.

The stack runs Prometheus and Grafana in Docker Compose, while host-level metrics are collected from:

- Prometheus Node Exporter on the host at port `9100`
- NVIDIA DCGM Exporter on the host at port `9400`

Grafana is provisioned automatically with a Prometheus datasource and a dashboard named `Host CPU, Temps, and GPU`.

## What It Monitors

- CPU utilization
- CPU load averages
- CPU temperature history
- NVMe and host thermal zone temperatures
- NVIDIA GPU utilization
- NVIDIA GPU temperature and memory temperature
- NVIDIA GPU power usage
- NVIDIA GPU framebuffer memory usage

## Requirements

- Docker with Docker Compose
- `make`
- `curl` and `tar`
- Linux host for the provided Node Exporter systemd installation
- NVIDIA driver, NVIDIA Container Toolkit, and a working `nvidia-smi` command for GPU metrics

## Quick Start

Start Prometheus and Grafana:

```bash
make up
```

Open:

- Grafana: http://localhost:3000
- Prometheus: http://localhost:9090

Default Grafana login:

```text
username: admin
password: admin
```

The dashboard is provisioned under the `Monitoring` folder.

## Host Metrics Setup

Install and start Prometheus Node Exporter as a systemd service:

```bash
make install-node-exporter
```

Check its status:

```bash
make status-node-exporter
```

Remove it:

```bash
make uninstall-node-exporter
```

Prometheus scrapes Node Exporter at:

```text
host.docker.internal:9100
```

## GPU Metrics Setup

First verify the NVIDIA prerequisites:

```bash
make check-gpu-exporter-prereqs
```

Install and start NVIDIA DCGM Exporter:

```bash
make install-gpu-exporter
```

Check its status:

```bash
make status-gpu-exporter
```

Remove it:

```bash
make uninstall-gpu-exporter
```

Prometheus scrapes DCGM Exporter at:

```text
host.docker.internal:9400
```

## Common Commands

```bash
make up        # Pull images, validate compose config, and start services
make down      # Stop and remove compose services
make restart   # Restart compose services
make logs      # Follow compose logs
make ps        # Show compose service status
make config    # Validate and render Docker Compose config
make pull      # Pull compose images
```

## Project Structure

```text
.
├── docker-compose.yml
├── Makefile
├── prometheus/
│   └── prometheus.yml
└── grafana/
    ├── dashboards/
    │   └── host-temperatures-cpu-gpu.json
    └── provisioning/
        ├── dashboards/
        │   └── dashboards.yml
        └── datasources/
            └── prometheus.yml
```

## Configuration Notes

Prometheus uses `host.docker.internal` to scrape host services from inside the Prometheus container. The Compose file adds this mapping through:

```yaml
extra_hosts:
  - "host.docker.internal:host-gateway"
```

If you run this stack on a Docker environment that does not support `host-gateway`, update `prometheus/prometheus.yml` with an address that Prometheus can use to reach the host exporters.

The Grafana admin credentials are set in `docker-compose.yml`. Change `GF_SECURITY_ADMIN_USER` and `GF_SECURITY_ADMIN_PASSWORD` before using this outside a trusted local environment.

## Data Persistence

Prometheus and Grafana data are stored in Docker volumes:

- `prometheus-data`
- `grafana-data`

Running `make down` stops the stack but keeps these volumes. Remove the volumes manually if you want a clean reset.
