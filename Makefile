.DEFAULT_GOAL := help

.PHONY: help test build run clean export-sources

EXPORT_TXT := $(HOME)/Downloads/didYouReallyWriteIt-sources.txt

help:
	@echo "Available targets:"
	@echo "  make test   - run Swift tests"
	@echo "  make build  - build the package"
	@echo "  make run    - run the executable"
	@echo "  make clean  - clean build artifacts"
	@echo "  make export-sources - dump Sources/didYouReallyWriteIt/*.swift to ~/Downloads"

test:
	xcodebuild test -scheme didYouReallyWriteIt-Package -destination 'platform=macOS,arch=arm64'

build:
	swift build

run:
	swift run

clean:
	swift package clean

export-sources:
	find Sources/didYouReallyWriteIt -name '*.swift' | sort | while read -r f; do \
		echo "=== $$f ==="; \
		cat "$$f"; \
		echo; \
	done > "$(EXPORT_TXT)"
	@echo "Wrote $(EXPORT_TXT)"
