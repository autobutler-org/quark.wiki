.DEFAULT_GOAL := help
MD_FILES := $(shell find . -name '*.md' -not -path './.git/*')

.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_/-]+:.*?## ' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}'

.PHONY: check
check: check/lint check/links ## Run all checks

.PHONY: check/lint
check/lint: ## Lint every markdown page
	npx --yes markdownlint-cli $(MD_FILES)

.PHONY: fix
fix: ## Auto-fix what markdownlint can fix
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
