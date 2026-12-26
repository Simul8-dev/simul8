# SPDX-FileCopyrightText: Copyright Logically Magic Inc. <hello@logicallymagic.com>
# SPDX-FileCopyrightText: Copyright Hamid Jahanzad <Hamid@Jahanzad.com>
# SPDX-FileCopyrightText: Copyright Contributors to the Simul8
# SPDX-License-Identifier: Apache-2.0

# Makefile - simul8/ extension group (the serv8/dev8 extension pattern).
#
# Group build in DAG order: the simul8-sdk facade first, then the services.
# There is NO docker-compose here: the platform group (../sentin8/) owns the
# dev infrastructure (PostgreSQL + Valkey), and this extension's services
# consume it over their certificate identity. Each child service repo is an
# independent Cargo workspace, so this file is convenience, not necessity.
#
# Design references: simul8/DESIGN.md, the programme design of record at the
# tree root (`design/sentin8-simul8-simulators-design.md`), the registration
# contract in `registry.md`.

SHELL := /bin/bash
CARGO ?= cargo

TREE_ROOT := $(abspath ..)
ROOT_ENV := $(TREE_ROOT)/.env
GROUP_ENV := $(CURDIR)/.env
CLI_DIR := $(TREE_ROOT)/sentin8/sentin8-cli
CLI_RELEASE := $(CLI_DIR)/target/release/sentin8-cli
CLI_DEBUG := $(CLI_DIR)/target/debug/sentin8-cli
CLI_BIN := $(firstword $(wildcard $(CLI_RELEASE)) $(wildcard $(CLI_DEBUG)))
CLI ?= $(CLI_BIN)
CLI_RUN = $(if $(CLI_BIN),$(CLI_BIN),$(CLI))

CLI_REQUIRED = test -x "$(CLI_RUN)" || { \
        echo "ERROR: sentin8-cli not found (looked for release, then debug, under $(CLI_DIR)/target)." >&2; \
        echo "       Build it with:  make -C $(TREE_ROOT)/sentin8 build-cli" >&2; \
        exit 1; \
}

COMMA := ,
SPACE := $(subst ,, )

# The simulator families. Order matters only for reading convenience: the
# control plane first, then the protocol families.
SERVICE_KINDS := control mobile mail push pki identity cards payments data
SERVICE_TYPES := $(addprefix simul8:,$(SERVICE_KINDS))
GROUP_SCOPE := $(subst $(SPACE),$(COMMA),$(SERVICE_TYPES))

sqlx_env = set -a; [ -f ../.env ] && . ../.env; set +a; export SQLX_OFFLINE=true

SENTIN8_TLS_CA_PEM ?= $(HOME)/.sentin8/acme/classical/ca/root-ca.crt
SENTIN8_TLS_CLIENT_CA_PEM ?= $(SENTIN8_TLS_CA_PEM)
export SENTIN8_TLS_CA_PEM SENTIN8_TLS_CLIENT_CA_PEM
export SENTIN8_RUN_DIR = $(if $(XDG_RUNTIME_DIR),$(XDG_RUNTIME_DIR)/sentin8,$(TREE_ROOT)/tmp/sentin8)
export SENTIN8_SECRETS_DIR = $(HOME)/.sentin8/secrets
export SENTIN8_M2M_CREDENTIALS_DIR = $(SENTIN8_SECRETS_DIR)/m2m-credentials
export SENTIN8_DOMAIN ?= local.sentin8.dev

CLI_ENV = set -a; [ -f $(ROOT_ENV) ] && . $(ROOT_ENV); [ -f $(GROUP_ENV) ] && . $(GROUP_ENV); set +a;

SERVICES := $(SERVICE_KINDS)
SDK_DIR := simul8-sdk
SERVICE_DIRS := $(addprefix simul8-,$(SERVICE_KINDS))

stamp_env = SENTIN8_BUILD_PROFILE=$(if $(RELEASE),release,debug) SENTIN8_GIT_SHA=$$(git rev-parse --short HEAD 2>/dev/null)

.PHONY: help init enroll build build-sdk build-services test sqlx-prepare openapi clean status start stop

help: ## Show this help
	@echo "simul8/ extension group"
	@grep -E '^[a-z0-9-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2}'

init: ## Create the simul8 database and apply every service's SQL
	@$(CLI_REQUIRED)
	@$(CLI_ENV) $(CLI_RUN) vertical init $(SERVICE_DIRS)

enroll: ## Register services, scopes, triggers and schedules with the platform
	@$(CLI_REQUIRED)
	@$(CLI_ENV) $(CLI_RUN) vertical enroll $(SERVICE_DIRS)

build: build-sdk build-services ## Build the group in DAG order (SDK, services)

build-sdk: ## Build the simul8 namespace facade workspace
	cd $(SDK_DIR) && $(call stamp_env) $(CARGO) build --workspace --release

build-services: ## Build every service
	@set -e; for s in $(SERVICES); do \
		echo "== simul8-$$s"; \
		( cd simul8-$$s && $(call stamp_env) $(CARGO) build --workspace --release ); \
	done

test: ## Run every service's test suite
	@set -e; for s in $(SERVICES); do \
		echo "== simul8-$$s"; \
		( cd simul8-$$s && $(sqlx_env) && $(CARGO) test --workspace ); \
	done

sqlx-prepare: ## Regenerate the .sqlx offline caches against the live dev DB
	@set -e; for s in $(SERVICES); do \
		echo "== simul8-$$s"; \
		( cd simul8-$$s && $(sqlx_env) && unset SQLX_OFFLINE && $(CARGO) sqlx prepare --workspace ); \
	done

# The market, clearing and open-finance families ship as enrolled services
# too; they are not in the core build order above but their specs publish the
# same way (site API pages harvest docs/openapi.json).
SPEC_SERVICES := $(SERVICES) clearing markets openbanking

openapi: ## Dump each service's OpenAPI document to docs/openapi.json
	@set -e; for s in $(SPEC_SERVICES); do \
		echo "== simul8-$$s"; \
		( cd simul8-$$s && $(sqlx_env) && mkdir -p docs && \
		  $(CARGO) run --quiet -- --print-registration --section=openapi > docs/openapi.json ); \
	done

status: ## Show this extension's services in the captain fleet
	@$(CLI_REQUIRED)
	@$(CLI_RUN) captain services --no-infra 2>&1 | grep -E "simul8:" \
		|| echo "  (no simul8 instances reported - is the captain up and authenticated?)"

clean: ## Remove build output for every service
	@for s in $(SERVICES); do ( cd simul8-$$s && $(CARGO) clean ) 2>/dev/null || true; done

# -- fleet lifecycle ------------------------------------------------------
# The serv8 pattern: idempotent when the captain is up (API join), scoped
# cold boot when it is down.
start: ## Start this group's services (idempotent; captain up or cold)
	set -a; [ -f $(ROOT_ENV) ] && . $(ROOT_ENV); [ -f $(GROUP_ENV) ] && . $(GROUP_ENV); set +a; \
	export SENTIN8_RUN_DIR="$(if $(XDG_RUNTIME_DIR),$(XDG_RUNTIME_DIR)/sentin8,$(TREE_ROOT)/tmp/sentin8)"; \
	export SENTIN8_LOG_DIR="$(TREE_ROOT)/logs"; \
	export SENTIN8_CAPTAIN_SOCK="$(SENTIN8_RUN_DIR)/captain.sock"; \
	if $(CLI_RUN) captain services --no-infra >/dev/null 2>&1; then \
		echo "captain up - starting simul8 (idempotent): $(SERVICE_TYPES)"; \
		$(CLI_RUN) captain start "$(GROUP_SCOPE)" || { \
			echo "" >&2; \
			echo "ERROR: the running captain could not spawn a simul8 binary." >&2; \
			echo "       Enroll this group so its binaries are recorded:" >&2; \
			echo "         make -C $(CURDIR) enroll" >&2; \
			exit 1; \
		}; \
	else \
		echo "captain down - scoped boot: $(GROUP_SCOPE)"; \
		export SENTIN8_SERVICES="$(GROUP_SCOPE)"; \
		$(CLI_RUN) captain start; \
	fi

stop: ## Stop ONLY this group's instances; captain + platform stay up
	@set -a; [ -f $(ROOT_ENV) ] && . $(ROOT_ENV); [ -f $(GROUP_ENV) ] && . $(GROUP_ENV); set +a; \
	export SENTIN8_RUN_DIR="$(if $(XDG_RUNTIME_DIR),$(XDG_RUNTIME_DIR)/sentin8,$(TREE_ROOT)/tmp/sentin8)"; \
	export SENTIN8_CAPTAIN_SOCK="$(SENTIN8_RUN_DIR)/captain.sock"; \
	if ! $(CLI_RUN) captain services --no-infra >/dev/null 2>&1; then \
		echo "(captain not running - nothing to stop)"; exit 0; \
	fi; \
	keys="$$($(CLI_RUN) captain services --no-infra 2>/dev/null | awk -v types="$(SERVICE_TYPES)" 'BEGIN{split(types,t," "); for(i in t) want[t[i]]=1} want[$$1]{print $$(NF-1)}')"; \
	if [ -z "$$keys" ]; then echo "(no simul8 instances running)"; exit 0; fi; \
	for k in $$keys; do echo "stopping $$k"; $(CLI_RUN) captain stop-instance "$$k" || exit 1; done
