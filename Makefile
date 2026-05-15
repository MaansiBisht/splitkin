.PHONY: help install up down logs reset migrate generate seed dev build start test test-watch lint typecheck format prod-up prod-down

help:
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-20s\033[0m %s\n", $$1, $$2}'

install: ## Install JS deps with pnpm
	pnpm install

up: ## Start postgres + redis (dev infra only)
	docker compose up -d postgres redis

down: ## Stop all services
	docker compose down

reset: ## Wipe all containers + volumes
	docker compose down -v

logs: ## Tail infra logs
	docker compose logs -f postgres redis

generate: ## Generate Drizzle migrations from schema
	pnpm db:generate

migrate: ## Apply Drizzle migrations
	pnpm db:migrate

seed: ## Seed dev data
	pnpm db:seed

dev: ## Run Next.js dev server
	pnpm dev

build: ## Production build
	pnpm build

start: ## Start production server (after build)
	pnpm start

test: ## Run unit tests
	pnpm test

test-watch: ## Watch unit tests
	pnpm test:watch

lint: ## Biome check
	pnpm lint

typecheck: ## tsc --noEmit
	pnpm typecheck

format: ## Biome format
	pnpm format

prod-up: ## Start full stack including web + worker
	docker compose --profile prod up -d --build

prod-down: ## Stop full stack
	docker compose --profile prod down
