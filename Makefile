# ──────────────────────────────────────────────────────────────
# Vesting Cliff Drip Stream – Build & Test Makefile
# ──────────────────────────────────────────────────────────────

CONTRACT_NAME = vesting_cliff_drip_stream
WASM_OUTPUT   = target/wasm32-unknown-unknown/release/$(CONTRACT_NAME).wasm
OPTIMIZED     = target/$(CONTRACT_NAME).optimized.wasm

.PHONY: all build test optimize clean fmt lint check help

all: build

## help: Show available make targets
help:
	@echo "Usage: make <target>"
	@echo ""
	@grep -E '^## [a-z]' $(MAKEFILE_LIST) | sed 's/## //' | awk -F': ' '{printf "  %-12s %s\n", $$1, $$2}'

## build: Compile the contract to WASM
build:
	cargo build --target wasm32-unknown-unknown --release

## test: Run all unit tests (native target, with testutils)
test:
	cargo test --features testutils

## optimize: Optimize the WASM binary with Stellar CLI
optimize: build
	stellar contract optimize --wasm $(WASM_OUTPUT) --wasm-out $(OPTIMIZED)
	@echo "Optimized: $(OPTIMIZED)"
	@ls -lh $(OPTIMIZED)

## fmt: Format source code with rustfmt
fmt:
	cargo fmt --all

## lint: Run clippy lints (warnings as errors)
lint:
	cargo clippy --all-targets --all-features -- -D warnings

## check: Type-check without building
check:
	cargo check --all-targets --all-features

## clean: Remove build artifacts
clean:
	cargo clean
