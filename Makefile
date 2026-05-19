SHELL := /bin/bash

COMPOSE ?= docker compose
NODE_EXPORTER_VERSION ?= 1.11.1
NODE_EXPORTER_ARCHIVE := node_exporter-$(NODE_EXPORTER_VERSION).linux-amd64.tar.gz
NODE_EXPORTER_URL := https://github.com/prometheus/node_exporter/releases/download/v$(NODE_EXPORTER_VERSION)/$(NODE_EXPORTER_ARCHIVE)
DCGM_EXPORTER_IMAGE ?= nvcr.io/nvidia/k8s/dcgm-exporter:4.5.3-4.8.2-distroless
DCGM_EXPORTER_NAME ?= llm-monitor-dcgm-exporter

.PHONY: up down restart logs ps pull config \
	install-node-exporter uninstall-node-exporter status-node-exporter \
	check-gpu-exporter-prereqs install-gpu-exporter uninstall-gpu-exporter status-gpu-exporter

up: pull config
	$(COMPOSE) up -d

down:
	$(COMPOSE) down

restart:
	$(COMPOSE) restart

logs:
	$(COMPOSE) logs -f

ps:
	$(COMPOSE) ps

pull:
	$(COMPOSE) pull

config:
	$(COMPOSE) config

install-node-exporter:
	tmp_dir="$$(mktemp -d)"; \
	trap 'rm -rf "$$tmp_dir"' EXIT; \
	curl -fsSL "$(NODE_EXPORTER_URL)" -o "$$tmp_dir/$(NODE_EXPORTER_ARCHIVE)"; \
	tar -xzf "$$tmp_dir/$(NODE_EXPORTER_ARCHIVE)" -C "$$tmp_dir"; \
	sudo install -m 0755 "$$tmp_dir/node_exporter-$(NODE_EXPORTER_VERSION).linux-amd64/node_exporter" /usr/local/bin/node_exporter; \
	if ! id node_exporter >/dev/null 2>&1; then sudo useradd --system --no-create-home --shell /usr/sbin/nologin node_exporter; fi; \
	printf '%s\n' \
		'[Unit]' \
		'Description=Prometheus Node Exporter' \
		'Wants=network-online.target' \
		'After=network-online.target' \
		'' \
		'[Service]' \
		'User=node_exporter' \
		'Group=node_exporter' \
		'Type=simple' \
		'ExecStart=/usr/local/bin/node_exporter --web.listen-address=:9100' \
		'Restart=always' \
		'' \
		'[Install]' \
		'WantedBy=multi-user.target' | sudo tee /etc/systemd/system/node_exporter.service >/dev/null; \
	sudo systemctl daemon-reload; \
	sudo systemctl enable --now node_exporter; \
	sudo systemctl status --no-pager node_exporter

uninstall-node-exporter:
	sudo systemctl disable --now node_exporter || true
	sudo rm -f /etc/systemd/system/node_exporter.service /usr/local/bin/node_exporter
	sudo systemctl daemon-reload

status-node-exporter:
	systemctl status --no-pager node_exporter

check-gpu-exporter-prereqs:
	@command -v nvidia-smi >/dev/null 2>&1 || { \
		echo "ERROR: nvidia-smi is not installed. Install the NVIDIA driver first."; \
		exit 1; \
	}
	@nvidia-smi >/dev/null 2>&1 || { \
		echo "ERROR: nvidia-smi cannot communicate with the NVIDIA driver."; \
		echo "Fix the host NVIDIA driver before starting dcgm-exporter."; \
		exit 1; \
	}
	@command -v nvidia-ctk >/dev/null 2>&1 || { \
		echo "ERROR: nvidia-ctk is not installed. Install NVIDIA Container Toolkit."; \
		echo "Ubuntu quick path:"; \
		echo "  sudo apt-get install -y nvidia-container-toolkit"; \
		echo "  sudo nvidia-ctk runtime configure --runtime=docker"; \
		echo "  sudo systemctl restart docker"; \
		exit 1; \
	}
	@docker info --format '{{json .Runtimes}}' | grep -q nvidia || { \
		echo "ERROR: Docker is not configured with the NVIDIA runtime."; \
		echo "Run:"; \
		echo "  sudo nvidia-ctk runtime configure --runtime=docker"; \
		echo "  sudo systemctl restart docker"; \
		exit 1; \
	}
	@docker run --rm --gpus all nvidia/cuda:12.9.1-base-ubuntu24.04 nvidia-smi >/dev/null

install-gpu-exporter: check-gpu-exporter-prereqs
	docker rm -f "$(DCGM_EXPORTER_NAME)" >/dev/null 2>&1 || true
	docker pull "$(DCGM_EXPORTER_IMAGE)"
	docker run -d \
		--name "$(DCGM_EXPORTER_NAME)" \
		--gpus all \
		--cap-add SYS_ADMIN \
		--restart always \
		-p 9400:9400 \
		"$(DCGM_EXPORTER_IMAGE)"

uninstall-gpu-exporter:
	docker rm -f "$(DCGM_EXPORTER_NAME)"

status-gpu-exporter:
	docker ps --filter "name=$(DCGM_EXPORTER_NAME)"
