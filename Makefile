# Dev tasks. `make help` lists targets.
IMAGE ?= fivem-docker:latest
SHELL_FILES := entrypoint.sh healthcheck.sh lib/*.sh

.DEFAULT_GOAL := help

.PHONY: help lint test check build clean

help: ## list targets
	@grep -hE '^[a-z][a-zA-Z0-9_-]*:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN{FS=":.*?## "}{printf "  %-10s %s\n", $$1, $$2}'

lint: ## shellcheck all scripts
	shellcheck $(SHELL_FILES)

test: ## run bats unit tests
	bats test/

check: lint test ## lint + test

build: ## build the docker image
	docker build -t $(IMAGE) .

clean: ## remove the built image
	-docker image rm $(IMAGE)
