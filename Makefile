.PHONY: lint lint-swift lint-js lint-design package install-bridge

lint: lint-swift lint-js lint-design

package:
	node scripts/package-app.mjs

install-bridge:
	node scripts/install-notch-bridge.mjs

lint-swift:
	@set -eu; \
		toolchain_usr="$$(dirname "$$(dirname "$$(xcrun --find swiftc)")")"; \
		framework="$$toolchain_usr/lib/sourcekitdInProc.framework"; \
		lint_dir="$$(mktemp -d)"; \
		trap 'rm -f "$$lint_dir/lint-swift-comments"; rmdir "$$lint_dir"' EXIT; \
		swiftc -import-objc-header "$$framework/Headers/sourcekitd.h" \
			-F "$$toolchain_usr/lib" -framework sourcekitdInProc \
			-Xlinker -rpath -Xlinker "$$toolchain_usr/lib" \
			scripts/lint-swift-comments.swift -o "$$lint_dir/lint-swift-comments"; \
		find Sources scripts tests -type f -name '*.swift' \
			-exec "$$lint_dir/lint-swift-comments" Package.swift {} +
	swift format lint --strict --recursive Package.swift Sources scripts tests

lint-js:
	npm run lint:js

lint-design:
	node scripts/lint-design-comments.mjs
