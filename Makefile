APP_NAME     = Run
BUNDLE_NAME  = $(APP_NAME).app
DERIVED_DATA = .build/xcode
PRODUCT      = $(DERIVED_DATA)/Build/Products/Release/$(BUNDLE_NAME)
SIGN_ID     ?= -

.PHONY: all build bundle test clean install

all: bundle

# Universal Release build of the Xcode project, ad-hoc signed by default.
# Override SIGN_ID with a real identity to sign for distribution.
build:
	xcodebuild \
		-project Run.xcodeproj \
		-scheme $(APP_NAME) \
		-configuration Release \
		-destination "generic/platform=macOS" \
		-derivedDataPath $(DERIVED_DATA) \
		-quiet \
		ARCHS="arm64 x86_64" \
		ONLY_ACTIVE_ARCH=NO \
		CODE_SIGN_STYLE=Manual \
		CODE_SIGN_IDENTITY="$(SIGN_ID)" \
		DEVELOPMENT_TEAM= \
		build

bundle: build
	@rm -rf $(BUNDLE_NAME)
	@ditto $(PRODUCT) $(BUNDLE_NAME)
	@echo "Built $(BUNDLE_NAME)"

test:
	swift test --package-path Packages/RunCore

install: bundle
	@rm -rf /Applications/$(BUNDLE_NAME)
	@ditto $(BUNDLE_NAME) /Applications/$(BUNDLE_NAME)
	@echo "Installed to /Applications/$(BUNDLE_NAME)"

clean:
	@rm -rf $(BUNDLE_NAME) .build Packages/RunCore/.build
