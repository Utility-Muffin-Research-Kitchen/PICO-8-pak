SHELL := /bin/sh
ROOT := $(CURDIR)
TOOLCHAIN_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/mlp1-toolchain@sha256:66aac16fb8b07e663c9b4d66970f272df195a6eba98dfad8286eabbaa617faf9
XYLEM_IMAGE ?= ghcr.io/utility-muffin-research-kitchen/xylem-toolchain@sha256:060271ce8aa5d90043ed1b753da5c76e459d2fbd28628a4bfa96e0ae7eff40e7
PLATFORM ?= mlp1
PACKAGE := build/package/PICO8.pak
XYLEM_BIN_DIR := build/xylem/bin
XYLEM_STAMP := $(XYLEM_BIN_DIR)/.built

.PHONY: package-platform package-mlp1 package-mlp1-xylem package-rgdsplus-xylem check dist-pakrat clean

package-platform:
	@case "$(PLATFORM)" in \
	  mlp1) $(MAKE) package-mlp1 ;; \
	  mlp1-xylem|rgdsplus-xylem) $(MAKE) package-$(PLATFORM) ;; \
	  *) echo "unsupported platform: $(PLATFORM)" >&2; exit 1 ;; \
	esac

package-mlp1:
	mkdir -p $(PACKAGE)/bin $(PACKAGE)/art
	cp pak/launch.sh pak/launch-cart.sh pak/pak.json $(PACKAGE)/
	cp pak/bin/pico8-launch $(PACKAGE)/bin/
	cp LICENSE README.md $(PACKAGE)/
	cp pak/art/PICO8-photo.png pak/art/LICENSE-ASSETS.md $(PACKAGE)/art/
	cp pak/art/PICO8-grid.png pak/art/GRID-ICON-SOURCE.md $(PACKAGE)/art/
	cp pak/art/PICO8-wordmark.png pak/art/WORDMARK-SOURCE.md $(PACKAGE)/art/
	docker run --rm -v "$(ROOT):/workspace" -w /workspace "$(TOOLCHAIN_IMAGE)" sh -ec '\
	  aarch64-buildroot-linux-gnu-gcc -std=c11 -O2 -Wall -Wextra src/wget.c $$(pkg-config --cflags --libs libcurl) -o $(PACKAGE)/bin/wget; \
	  aarch64-buildroot-linux-gnu-gcc -std=c11 -O2 -Wall -Wextra src/message.c $$(pkg-config --cflags --libs sdl2 SDL2_ttf) -o $(PACKAGE)/bin/pico8-message; \
	  aarch64-buildroot-linux-gnu-gcc -std=c11 -O2 -Wall -Wextra src/import.c $$(pkg-config --cflags --libs libpng openssl sqlite3) -lz -o $(PACKAGE)/bin/pico8-import'
	python3 scripts/check-package.py $(PACKAGE)

$(XYLEM_STAMP): src/wget.c src/message.c src/import.c Makefile
	mkdir -p $(XYLEM_BIN_DIR)
	docker run --rm -v "$(ROOT):/workspace" -w /workspace "$(XYLEM_IMAGE)" bash -ec '\
	  "$${CC}" -std=c11 -O2 -Wall -Wextra src/wget.c $$(pkg-config --cflags --libs libcurl) -o $(XYLEM_BIN_DIR)/wget; \
	  "$${CC}" -std=c11 -O2 -Wall -Wextra src/message.c $$(pkg-config --cflags --libs sdl2 SDL2_ttf) -o $(XYLEM_BIN_DIR)/pico8-message; \
	  "$${CC}" -std=c11 -O2 -Wall -Wextra src/import.c $$(pkg-config --cflags --libs libpng openssl sqlite3) -lz -o $(XYLEM_BIN_DIR)/pico8-import; \
	  "$${STRIP}" $(XYLEM_BIN_DIR)/wget $(XYLEM_BIN_DIR)/pico8-message $(XYLEM_BIN_DIR)/pico8-import'
	touch "$@"

package-mlp1-xylem package-rgdsplus-xylem: package-%: $(XYLEM_STAMP)
	python3 scripts/stage-xylem.py "$*" "$(XYLEM_BIN_DIR)" "build/$*/package/PICO8.pak"
	python3 scripts/check-package.py "build/$*/package/PICO8.pak"

check:
	python3 scripts/check.py
	python3 scripts/check-import.py

# Validate metadata parity and the package allowlist before distribution.
dist-pakrat: package-mlp1 package-mlp1-xylem package-rgdsplus-xylem
	mkdir -p build/dist dist
	rm -f build/dist/PICO8.mlp1.pak.zip dist/PICO8.mlp1.pak.zip dist/PICO8.mlp1-xylem.pak.zip dist/PICO8.rgdsplus-xylem.pak.zip
	cd build/package && zip -qr -X ../dist/PICO8.mlp1.pak.zip PICO8.pak
	cp build/dist/PICO8.mlp1.pak.zip dist/PICO8.mlp1.pak.zip
	cd build/mlp1-xylem/package && zip -qr -X ../../../dist/PICO8.mlp1-xylem.pak.zip PICO8.pak
	cd build/rgdsplus-xylem/package && zip -qr -X ../../../dist/PICO8.rgdsplus-xylem.pak.zip PICO8.pak
	shasum -a 256 dist/PICO8.mlp1.pak.zip dist/PICO8.mlp1-xylem.pak.zip dist/PICO8.rgdsplus-xylem.pak.zip

clean:
	rm -rf build dist
