PORT ?= 9298

.PHONY: up down logs

up:
	@mkdir -p $(HOME)/.aws/emulator
	STACKPORT_PORT=$(PORT) docker compose up -d --build

down:
	docker compose down

logs:
	docker compose logs -f
