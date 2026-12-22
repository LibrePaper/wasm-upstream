# Releases third-party WebAssembly builds with their licence files.
#
#   nix-shell -p curl unzip --run make
#
# Each upstream archive is pinned by sha256 in sources.lock. Every module is
# copied without modification, except Quarto, which is built here from its source
# with the patch in quarto/ and needs Docker. All stay under their upstream
# licence, and file names change so that one release can hold them all.
# `make clean` removes build/ and dist/.

CURL ?= curl -fL

LOCK := sources.lock
DOWNLOADS := build/downloads
DIST := dist
MODULES := pandoc.wasm harper.wasm page.wasm texyon.wasm quarto.wasm
PAYLOADS := $(MODULES) texyon-pack.tar.gz quarto.js
FILES := $(PAYLOADS) pandoc-COPYING.md pandoc-COPYRIGHT harper-LICENSE page-LICENSE page-THIRD_PARTY_NOTICES.md page-LICENSE-APACHE texyon-LICENSE texyon-THIRD_PARTY_NOTICES.md texyon-AGPL-3.0.txt texyon-GPL-2.0.txt texyon-LGPL-2.1.txt $(notdir $(wildcard quarto/licenses/*))

# lock_field NAME COLUMN prints one column of the sources.lock row called NAME.
lock_field = $(shell awk -v n='$(1)' '$$1 == n { print $$$(2) }' $(LOCK))

.PHONY: all release clean

.SECONDARY:

all: $(addprefix $(DIST)/,$(FILES)) $(DIST)/SHA256SUMS

# Download an archive, refuse it unless its sha256 matches sources.lock.
# Depending on the lock means a changed pin rebuilds everything after it,
# rather than releasing whatever an earlier build left in build/ and dist/.
$(DOWNLOADS)/%: $(LOCK)
	mkdir -p $(@D)
	$(CURL) -o $@.part '$(call lock_field,$*,2)'
	got=$$(sha256sum $@.part | cut -d' ' -f1); \
	want='$(call lock_field,$*,3)'; \
	if [ "$$got" != "$$want" ]; then rm -f $@.part; echo "$*: sha256 $$got does not match sources.lock" >&2; exit 1; fi
	mv $@.part $@

# Pandoc's official WebAssembly build, from its release.
build/pandoc: $(DOWNLOADS)/pandoc-wasm
	rm -rf $@ && mkdir -p $@
	# The folder inside the zip is named for the release (pandoc-3.14-wasm/ since 3.13).
	unzip -j -o $< '*/pandoc.wasm' '*/COPYING.md' '*/COPYRIGHT' -d $@

# Harper's slim wasm, from the harper.js npm package. The package's JavaScript
# glue only works with the wasm of the same release, so LibrePaper pins both
# to the same version.
build/harper: $(DOWNLOADS)/harper-js
	rm -rf $@ && mkdir -p $@
	tar -xzf $< -C $@ --strip-components=1 package/LICENSE package/dist/harper_wasm_slim_bg.wasm

# Page's wasm, from the page-validation-wasm npm package. The package's JavaScript
# glue only works with the wasm of the same release, so LibrePaper keeps a copy
# of that glue pinned to the same version. The npm package carries only the MIT
# licence, so the third-party notices (Adobe CMaps, BSD-3-Clause; tables adapted
# from PDF.js, Apache-2.0) come from the upstream tag.
build/page: $(DOWNLOADS)/page-wasm
	rm -rf $@ && mkdir -p $@
	tar -xzf $< -C $@ --strip-components=1 package/LICENSE package/dist/page_validation_bg.wasm

# TeXyoN's wasm and TeX pack are copied together from the same npm release.
build/texyon: $(DOWNLOADS)/texyon-wasm
	rm -rf $@ && mkdir -p $@
	tar -xzf $< -C $@ --strip-components=1 package/dist/texyon_wasm.wasm package/dist/texyon-pack.tar.gz package/LICENSE package/THIRD_PARTY_NOTICES.md package/licenses/AGPL-3.0.txt package/licenses/GPL-2.0.txt package/licenses/LGPL-2.1.txt

# Quarto's browser renderer, built from its source release with one patch: it also
# reports which source range each piece of the page's text came from. quarto.js
# only works with the quarto.wasm of the same build. Both files are overwritten.
build/quarto: $(DOWNLOADS)/quarto-q2 quarto/Dockerfile quarto/build.sh quarto/q2-text-provenance.patch
	mkdir -p $@
	image=$$(docker build -q quarto) && docker run --rm \
		-v '$(CURDIR)/$<:/source.tar.gz:ro' -v '$(CURDIR)/$@:/out' "$$image" /source.tar.gz /out
	touch $@

$(DIST)/quarto.wasm $(DIST)/quarto.js: $(DIST)/%: build/quarto
	mkdir -p $(@D) && cp $</$* $@
$(DIST)/quarto-%: quarto/licenses/quarto-%
	mkdir -p $(@D) && cp $< $@

$(DIST)/texyon.wasm: build/texyon
	mkdir -p $(@D) && cp $</dist/texyon_wasm.wasm $@
$(DIST)/texyon-pack.tar.gz: build/texyon
	mkdir -p $(@D) && cp $</dist/texyon-pack.tar.gz $@
$(DIST)/texyon-LICENSE: build/texyon
	mkdir -p $(@D) && cp $</LICENSE $@
$(DIST)/texyon-THIRD_PARTY_NOTICES.md: build/texyon
	mkdir -p $(@D) && cp $</THIRD_PARTY_NOTICES.md $@
$(DIST)/texyon-AGPL-3.0.txt: build/texyon
	mkdir -p $(@D) && cp $</licenses/AGPL-3.0.txt $@
$(DIST)/texyon-GPL-2.0.txt: build/texyon
	mkdir -p $(@D) && cp $</licenses/GPL-2.0.txt $@
$(DIST)/texyon-LGPL-2.1.txt: build/texyon
	mkdir -p $(@D) && cp $</licenses/LGPL-2.1.txt $@

$(DIST)/pandoc.wasm: build/pandoc
	mkdir -p $(@D) && cp $</pandoc.wasm $@
$(DIST)/pandoc-COPYING.md: build/pandoc
	mkdir -p $(@D) && cp $</COPYING.md $@
$(DIST)/pandoc-COPYRIGHT: build/pandoc
	mkdir -p $(@D) && cp $</COPYRIGHT $@
$(DIST)/harper.wasm: build/harper
	mkdir -p $(@D) && cp $</dist/harper_wasm_slim_bg.wasm $@
$(DIST)/harper-LICENSE: build/harper
	mkdir -p $(@D) && cp $</LICENSE $@
$(DIST)/page.wasm: build/page
	mkdir -p $(@D) && cp $</dist/page_validation_bg.wasm $@
$(DIST)/page-LICENSE: build/page
	mkdir -p $(@D) && cp $</LICENSE $@
$(DIST)/page-THIRD_PARTY_NOTICES.md: $(DOWNLOADS)/page-notices
	mkdir -p $(@D) && cp $< $@
$(DIST)/page-LICENSE-APACHE: $(DOWNLOADS)/page-apache
	mkdir -p $(@D) && cp $< $@

# Depends on this file too: .SECONDARY hides a missing payload from make, so a
# payload added here would otherwise be left out of an existing SHA256SUMS.
$(DIST)/SHA256SUMS: Makefile $(addprefix $(DIST)/,$(PAYLOADS))
	cd $(DIST) && sha256sum $(PAYLOADS) > SHA256SUMS

# Usage: make release TAG=vX.Y.Z. Bump the version whenever any upstream changes.
release: all
	@test -n "$(TAG)" || { echo "usage: make release TAG=vX.Y.Z" >&2; exit 1; }
	gh release create $(TAG) --repo LibrePaper/wasm-upstream --title $(TAG) \
		--notes "Third-party WebAssembly builds, unmodified except quarto.wasm. pandoc.wasm is Pandoc 3.14, GPL-2.0-or-later (pandoc-COPYING.md, pandoc-COPYRIGHT), source https://github.com/jgm/pandoc/releases/tag/3.14. harper.wasm is the slim wasm of harper.js 3.2.0, Apache-2.0 (harper-LICENSE), source https://github.com/Automattic/harper. page.wasm is the wasm of page-validation-wasm 0.12.1, MIT (page-LICENSE), with Adobe CMap resources under BSD-3-Clause and tables adapted from PDF.js under Apache-2.0 (page-THIRD_PARTY_NOTICES.md, page-LICENSE-APACHE), source https://github.com/JosephBARBIERDARNAL/page/tree/v0.12.1. texyon.wasm and texyon-pack.tar.gz are from @texyon/wasm 0.4.0, AGPL-3.0-or-later for the engine (texyon-LICENSE, texyon-THIRD_PARTY_NOTICES.md, texyon-AGPL-3.0.txt, texyon-GPL-2.0.txt, texyon-LGPL-2.1.txt), source https://github.com/texyon-org/texyon/tree/wasm-v0.4.0 and dependency sources https://github.com/texyon-org/texyon/releases/tag/vendor-deps. quarto.wasm and quarto.js are Quarto 2 v2.0.54 with the patch in quarto/, MIT (quarto-LICENSE), with other licences for parts of it (quarto-THIRD_PARTY_NOTICES.md and the other quarto- files), source https://github.com/quarto-dev/q2/tree/v2.0.54. See sources.lock for the pinned archives." \
		$(addprefix $(DIST)/,$(FILES)) $(DIST)/SHA256SUMS

clean:
	rm -rf build $(DIST)
