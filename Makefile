SWIFT_FLAGS ?=
BUNDLE = InkDesk_InkDeskCore.bundle
READER ?= full
ifeq ($(READER),full)
PREPARE_READER = reader
endif

.PHONY: app test verify format prepare reader

app: $(PREPARE_READER)
	swift build $(SWIFT_FLAGS) --only-use-versions-from-resolved-file -c release
	@set -eu; \
	bin=$$(swift build $(SWIFT_FLAGS) -c release --show-bin-path); \
	mkdir -p dist; \
	stage=$$(mktemp -d dist/.pack.XXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	app="$$stage/InkDesk.app"; \
	contents="$$app/Contents"; \
	mkdir -p "$$contents/MacOS" "$$contents/Resources"; \
	cp Packaging/Info.plist "$$contents/"; \
	cp Packaging/InkDesk.icns "$$contents/Resources/"; \
	cp "$$bin/InkDesk" "$$contents/MacOS/"; \
	ditto "$$bin/$(BUNDLE)" "$$contents/Resources/$(BUNDLE)"; \
	cp "$$bin/../../checkouts/ZIPFoundation/LICENSE" "$$contents/Resources/ZIPFoundation-LICENSE.txt"; \
	if test -d "$$bin/ZIPFoundation_ZIPFoundation.bundle"; then \
		ditto "$$bin/ZIPFoundation_ZIPFoundation.bundle" "$$contents/Resources/ZIPFoundation_ZIPFoundation.bundle"; \
	fi; \
	codesign --force --sign - --timestamp=none "$$app"; \
	sh Packaging/verify-app.sh "$$app" "$(READER)"; \
	if test -d dist/InkDesk.app; then mv dist/InkDesk.app "$$stage/previous.app"; fi; \
	mv "$$app" dist/InkDesk.app; \
	echo "Built dist/InkDesk.app"

prepare: reader
	swift package $(SWIFT_FLAGS) --only-use-versions-from-resolved-file resolve

reader:
	sh Packaging/prepare-reader.sh

test: $(PREPARE_READER)
	swift test $(SWIFT_FLAGS) --only-use-versions-from-resolved-file

verify: test app
	sh Packaging/verify-app.sh dist/InkDesk.app

format:
	xcrun swift-format format --in-place --recursive Sources Tests
	xcrun swift-format format --in-place Package.swift
