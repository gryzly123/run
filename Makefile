APP_NAME    = Run
BUNDLE_NAME = $(APP_NAME).app
BINARY_NAME = autorun
APP_DIR     = $(BUNDLE_NAME)/Contents
BUNDLE_ID   = eu.kniedzwiecki.run
MIN_OS      = 14.0
SIGN_ID    ?= -

.PHONY: all build bundle clean install

all: bundle

build:
	swift build -c release --arch arm64 --arch x86_64

bundle: build
	@rm -rf $(BUNDLE_NAME)
	@mkdir -p $(APP_DIR)/MacOS $(APP_DIR)/Resources
	@lipo -create \
		.build/arm64-apple-macosx/release/$(BINARY_NAME) \
		.build/x86_64-apple-macosx/release/$(BINARY_NAME) \
		-output $(APP_DIR)/MacOS/$(APP_NAME)
	@printf 'APPL????' > $(APP_DIR)/PkgInfo
	@cp Info.plist $(APP_DIR)/Info.plist
	@/usr/libexec/PlistBuddy \
		-c "Set :CFBundleIdentifier $(BUNDLE_ID)" \
		-c "Add :CFBundleIconFile string AppIcon" \
		-c "Add :CFBundleIconName string AppIcon" \
		-c "Add :LSMinimumSystemVersion string $(MIN_OS)" \
		$(APP_DIR)/Info.plist
	@xcrun actool Assets.xcassets \
		--compile $(APP_DIR)/Resources \
		--platform macosx \
		--minimum-deployment-target $(MIN_OS) \
		--app-icon AppIcon \
		--output-partial-info-plist /tmp/run-actool.plist
	@codesign --force --options runtime --sign "$(SIGN_ID)" $(BUNDLE_NAME)
	@echo "Built $(BUNDLE_NAME)"

install: bundle
	@cp -r $(BUNDLE_NAME) /Applications/$(BUNDLE_NAME)
	@echo "Installed to /Applications/$(BUNDLE_NAME)"

clean:
	@rm -rf $(BUNDLE_NAME) .build
