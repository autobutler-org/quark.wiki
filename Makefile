.DEFAULT_GOAL := help
MD_FILES := $(shell find . -name '*.md' -not -path './.git/*')

# Shared lint rules live in the main repo. We fetch rather than copy so there is
# exactly one source of truth and nothing to drift.
LINT_BASE_URL := https://raw.githubusercontent.com/autobutler-org/quark/main/.markdownlint.yaml
LINT_BASE := .markdownlint.base.yaml

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_/-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

.PHONY: check
check: check/lint check/links ## Run all checks

.PHONY: lint/base
lint/base: ## Fetch the shared markdownlint rules from autobutler-org/quark
	@if [ -f $(LINT_BASE) ]; then \
		echo "Using existing $(LINT_BASE) (CI supplies its own checkout)."; \
	else \
		curl -fsSL -o $(LINT_BASE) $(LINT_BASE_URL) \
			|| { echo "Could not fetch $(LINT_BASE_URL)"; exit 1; }; \
	fi

.PHONY: check/lint
check/lint: lint/base ## Lint every markdown page
	npx --yes markdownlint-cli $(MD_FILES)

.PHONY: fix
fix: lint/base ## Auto-fix what markdownlint can fix
	npx --yes markdownlint-cli --fix $(MD_FILES)

.PHONY: check/links
check/links: ## Verify every relative link points at a file that exists
	@bash scripts/check-links.sh

.PHONY: pages
pages: ## List every wiki page
	@printf '%s\n' $(MD_FILES) | sed 's|^\./||' | sort

.PHONY: bundle
bundle: ## Concatenate every page into bundle.txt (for feeding to an LLM)
	@rm -f bundle.txt
	@for f in $(MD_FILES); do \
		printf '\n\n===== FILE: %s =====\n\n' "$${f#./}" >> bundle.txt; \
		cat "$$f" >> bundle.txt; \
	done
	@echo "Wrote bundle.txt ($$(wc -l < bundle.txt) lines, $$(wc -c < bundle.txt) bytes)"
