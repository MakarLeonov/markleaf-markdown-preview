APP := build/Markleaf.app
EXT := $(APP)/Contents/PlugIns/MarkleafPreview.appex
FLAGS := -swift-version 6 -parse-as-library -target $(shell uname -m)-apple-macosx14.0 -O -whole-module-optimization
# Swift 6.2 can reuse an incompatible PDFKit module across app and extension builds.
CACHE ?= build/ModuleCache
RENDERER := $(wildcard Renderer/*.swift)
SAMPLES := Samples/Маршрут.md Samples/Маршрут.json Samples/Маршрут.yaml
SIGN := codesign --force --sign - --timestamp=none --options runtime

.PHONY: all test verify install
all: verify

build/Markleaf.icns: Tools/AppIcon.swift
	mkdir -p build/Markleaf.iconset
	swift -module-cache-path $(CACHE)/App Tools/AppIcon.swift build/Markleaf.iconset
	iconutil -c icns build/Markleaf.iconset -o $@

build/MarkleafPreview: $(RENDERER) Extension/PreviewProvider.swift
	mkdir -p build
	swiftc $(FLAGS) -module-cache-path $(CACHE)/Extension -application-extension -module-name MarkleafPreview $^ -Xlinker -e -Xlinker _NSExtensionMain -o $@

build/Markleaf: App/MarkleafApp.swift
	mkdir -p build
	swiftc $(FLAGS) -module-cache-path $(CACHE)/App $< -o $@

$(APP)/Contents/_CodeSignature/CodeResources: build/MarkleafPreview build/Markleaf build/Markleaf.icns \
    App/Info.plist App/Markleaf.entitlements Extension/Info.plist Extension/Preview.entitlements \
    Extension/Reading.css $(SAMPLES) Makefile
	plutil -lint App/Info.plist App/Markleaf.entitlements Extension/Info.plist Extension/Preview.entitlements
	mkdir -p $(EXT)/Contents/MacOS $(EXT)/Contents/Resources
	cp build/MarkleafPreview $(EXT)/Contents/MacOS/
	cp Extension/Info.plist $(EXT)/Contents/
	cp Extension/Reading.css $(EXT)/Contents/Resources/
	$(SIGN) --entitlements Extension/Preview.entitlements $(EXT)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp build/Markleaf $(APP)/Contents/MacOS/
	cp App/Info.plist $(APP)/Contents/
	cp build/Markleaf.icns $(SAMPLES) $(APP)/Contents/Resources/
	$(SIGN) --entitlements App/Markleaf.entitlements $(APP)

verify: $(APP)/Contents/_CodeSignature/CodeResources
	codesign --verify --deep --strict --verbose=2 $(APP)

build/RendererTests: $(RENDERER) Tests/RendererTests.swift
	mkdir -p build
	swiftc $(FLAGS) -module-cache-path $(CACHE)/App $^ -o $@

test: build/RendererTests
	./build/RendererTests

install: verify
	@test ! -e "$$HOME/Applications/Markleaf.app" || { echo "Markleaf уже установлен. Закройте его и замените приложение вручную."; exit 1; }
	mkdir -p "$$HOME/Applications"
	ditto $(APP) "$$HOME/Applications/Markleaf.app"
	open "$$HOME/Applications/Markleaf.app"
