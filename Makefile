.PHONY: help fmt fmt-check lint validate test docs pre-commit ci release-dry-run clean

# Run with Terraform instead of OpenTofu: make test TOOL=terraform
TOOL    := tofu
MODULES := organization repository repositories
DIRS    := $(MODULES) examples

# Keep a Terraform run from touching OpenTofu's files (ADR 0001). Lock files are
# OpenTofu lock files (examples/ commits one), and `terraform init` rewrites
# them for registry.terraform.io. With any other TOOL, save each directory's
# lock file and put it back (or remove one that did not exist) when the recipe
# exits, even on failure. That TOOL also gets its own data directory, so
# OpenTofu never finds Terraform's providers in .terraform/.
ifeq ($(TOOL),tofu)
ISOLATE :=
else
ISOLATE := export TF_DATA_DIR=.terraform-$(TOOL); \
	saved=$$(mktemp -d); \
	for d in $(DIRS); do if [ -f $$d/.terraform.lock.hcl ]; then cp $$d/.terraform.lock.hcl "$$saved/$$d.hcl"; fi; done; \
	trap 'for d in $(DIRS); do if [ -f "$$saved/$$d.hcl" ]; then cp "$$saved/$$d.hcl" $$d/.terraform.lock.hcl; else rm -f $$d/.terraform.lock.hcl; fi; done; rm -rf "$$saved"' EXIT INT TERM;
endif

help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*## "}; {printf "\033[36m%-16s\033[0m %s\n", $$1, $$2}'

fmt: ## Format all HCL files in place
	$(TOOL) fmt -recursive

fmt-check: ## Check formatting without changing files
	$(TOOL) fmt -recursive -check -diff

lint: ## Run tflint in every module and example
	tflint --init --config=$(CURDIR)/.tflint.hcl
	@set -e; for d in $(DIRS); do echo ">> tflint $$d"; tflint --chdir=$$d --config=$(CURDIR)/.tflint.hcl; done

validate: ## init (no backend) and validate every module and example
	@$(ISOLATE) set -e; for d in $(DIRS); do echo ">> validate $$d"; (cd $$d && $(TOOL) init -backend=false -input=false >/dev/null && $(TOOL) validate); done

test: ## Run native tests (mocked provider) in every module and example
	@$(ISOLATE) set -e; for d in $(DIRS); do echo ">> test $$d"; (cd $$d && $(TOOL) init -backend=false -input=false >/dev/null && $(TOOL) test); done

docs: ## Regenerate module README inputs/outputs with terraform-docs
	@set -e; for d in $(DIRS); do terraform-docs --config=$(CURDIR)/.terraform-docs.yml $$d; done

pre-commit: ## Run all pre-commit hooks against all files
	SKIP=conventional-pre-commit pre-commit run --all-files

ci: pre-commit validate test ## Run what CI runs (OpenTofu leg)

release-dry-run: ## Show the next version semantic-release would publish
	GITHUB_TOKEN=$$(gh auth token) npx semantic-release --dry-run --no-ci --branches $$(git rev-parse --abbrev-ref HEAD)

clean: ## Remove local .terraform and .terraform-<tool> directories
	find . -type d \( -name .terraform -o -name ".terraform-*" \) -prune -exec rm -rf {} +
