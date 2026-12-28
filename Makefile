.PHONY: lint lint-swift lint-js lint-design lint-issues lint-shared-constants lint-core-imports test test-swift test-js check package install-bridge

lint: lint-swift lint-js lint-design lint-issues lint-shared-constants lint-core-imports

test: test-swift test-js

check: lint test

package:
	node scripts/package-app.mjs

install-bridge:
	node scripts/install-notch-bridge.mjs

lint-swift:
	@set -eu; \
		toolchain_usr="$$(dirname "$$(dirname "$$(xcrun --find swiftc)")")"; \
		framework="$$toolchain_usr/lib/sourcekitdInProc.framework"; \
		bin=".build/lint-swift-comments"; \
		if [ ! -x "$$bin" ] || [ scripts/lint-swift-comments.swift -nt "$$bin" ]; then \
			mkdir -p .build; \
			swiftc -import-objc-header "$$framework/Headers/sourcekitd.h" \
				-F "$$toolchain_usr/lib" -framework sourcekitdInProc \
				-Xlinker -rpath -Xlinker "$$toolchain_usr/lib" \
				scripts/lint-swift-comments.swift -o "$$bin"; \
		fi; \
		find Sources scripts tests -type f -name '*.swift' \
			-exec "$$bin" Package.swift {} +
	swift format lint --strict --recursive Package.swift Sources scripts tests

lint-js:
	npm run lint:js

lint-design:
	node scripts/lint-design-comments.mjs

lint-issues:
	node scripts/lint-issues.mjs

lint-shared-constants:
	node scripts/lint-shared-constants.mjs

lint-core-imports:
	node scripts/lint-core-imports.mjs

test-swift:
	@set -eu; \
		toolchain_usr="$$(dirname "$$(dirname "$$(xcrun --find swiftc)")")"; \
		dev_root="$$(dirname "$$toolchain_usr")"; \
		frameworks_dir="$$dev_root/Library/Developer/Frameworks"; \
		usr_lib_dir="$$dev_root/Library/Developer/usr/lib"; \
		set --; \
		if [ -d "$$frameworks_dir" ]; then \
			set -- "$$@" -Xswiftc "-F$$frameworks_dir" -Xlinker "-F$$frameworks_dir" -Xlinker -rpath -Xlinker "$$frameworks_dir"; \
		fi; \
		if [ -d "$$usr_lib_dir" ]; then \
			set -- "$$@" -Xlinker "-L$$usr_lib_dir" -Xlinker -rpath -Xlinker "$$usr_lib_dir"; \
		fi; \
		swift test "$$@"

test-js:
	npm run test:js
