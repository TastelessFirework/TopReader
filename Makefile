.PHONY: test app smoke install package

INSTALL_DIR ?= $(HOME)/Applications
TESTING_PLUGIN := $(shell xcode-select -p)/usr/lib/swift/host/plugins/testing

test:
	@if [ -d "$(TESTING_PLUGIN)" ]; then \
		swift test --package-path Packages/TopReaderCore --disable-build-manifest-caching \
			-Xswiftc -plugin-path -Xswiftc "$(TESTING_PLUGIN)"; \
	else \
		swift test --package-path Packages/TopReaderCore; \
	fi

app:
	./Scripts/build-local.sh

smoke:
	./Scripts/smoke-local.sh

install: app
	mkdir -p "$(INSTALL_DIR)"
	ditto "build/TopReader.app" "$(INSTALL_DIR)/TopReader.app"
	@echo "Installed $(INSTALL_DIR)/TopReader.app"

package:
	./Scripts/package.sh
