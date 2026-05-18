APP_NAME    = Run
BUNDLE_NAME = $(APP_NAME).app
BINARY_NAME = autorun
BUILD_DIR   = .build/release
APP_DIR     = $(BUNDLE_NAME)/Contents

.PHONY: all build bundle clean install

all: bundle

build:
	swift build -c release

bundle: build
	@rm -rf $(BUNDLE_NAME)
	@mkdir -p $(APP_DIR)/MacOS
	@mkdir -p $(APP_DIR)/Resources
	@cp $(BUILD_DIR)/$(BINARY_NAME) $(APP_DIR)/MacOS/$(APP_NAME)
	@cp Info.plist $(APP_DIR)/Info.plist
	@echo "Built $(BUNDLE_NAME)"

install: bundle
	@cp -r $(BUNDLE_NAME) /Applications/$(BUNDLE_NAME)
	@echo "Installed to /Applications/$(BUNDLE_NAME)"

clean:
	@rm -rf $(BUNDLE_NAME) .build
