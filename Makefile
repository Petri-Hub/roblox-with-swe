.PHONY: check finish check-kit test-kit packages test build build-staging build-production test-on-system test-on-ocale format-apply format-check lint typecheck check-architecture test-architecture serve playtest test-playtest

-include .env

PLAY ?= smoke

export JEST_ROBLOX_OPEN_CLOUD_API_KEY
export JEST_ROBLOX_UNIVERSE_ID
export JEST_ROBLOX_PLACE_ID

# Roblox's API types come from the same luau-lsp release that rokit.toml pins.
luau_lsp_version := $(shell sed -nE 's/^luau-lsp = ".*@([^"]+)"/\1/p' rokit.toml)
roblox_types := .luau-lsp/roblox-$(luau_lsp_version).d.luau

# Wally hides the types its packages export, so they are added back after installing.
packages:
	wally install
	rojo sourcemap --output sourcemap.json
	wally-package-types --sourcemap sourcemap.json Packages/

# The quick checks: run after each round of edits. JOBS=1 on a busy computer.
check:
	@python3 -B scripts/check.py

# Once, before calling the work done: every check, then every play in Studio.
# PLAYS=none leaves the plays out and says so.
finish:
	@python3 -B scripts/check.py finish

# Fail when a kit part stopped doing what code written for kit.lock expects.
check-kit:
	@python3 -B scripts/kit check

# Tests of the kit's own tools.
test-kit:
	python3 -B scripts/test_check.py
	python3 -B -m unittest discover -q -s scripts/kit

format-apply:
	stylua src tests

format-check:
	stylua src tests --check

lint:
	selene src tests

$(roblox_types):
	mkdir -p $(@D)
	curl --fail --location --silent --show-error --retry 3 --output $@.part \
		https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/$(luau_lsp_version)/scripts/globalTypes.d.luau
	mv $@.part $@

typecheck: $(roblox_types)
	rojo sourcemap --output sourcemap.json
	luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json \
		--definitions=@roblox=$(roblox_types) --ignore='**/Packages/**' src

check-architecture:
	python3 scripts/architecture check

test-architecture:
	python3 -B -m unittest discover -q -s scripts/architecture

Packages:
	$(MAKE) packages

# Play the game in Studio, following playtests/$(PLAY).play.
playtest: | Packages
	@python3 -B scripts/playtest run $(PLAY)

test-playtest:
	python3 -B scripts/playtest/test_playtest.py

dist:
	mkdir -p dist

build: dist
	rojo build --output ./dist/development.rbxlx

build-staging: dist
	rojo build --output ./dist/staging.rbxlx

build-production: dist
	rojo build --output ./dist/production.rbxlx

# Specs in Lune, without Studio. SPEC=Name runs the matching files only.
test:
	@lune run scripts/test "$(SPEC)"

test-on-system:
	jest-roblox-cli

test-on-ocale:
	jest-roblox-cli --backend open-cloud

serve:
	rojo serve
