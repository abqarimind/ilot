DEV := /Library/Developer/CommandLineTools/Library/Developer
TESTFLAGS := -Xswiftc -F$(DEV)/Frameworks -Xswiftc -I$(DEV)/usr/lib \
	-Xlinker -F$(DEV)/Frameworks -Xlinker -rpath -Xlinker $(DEV)/Frameworks \
	-Xlinker -L$(DEV)/usr/lib -Xlinker -rpath -Xlinker $(DEV)/usr/lib
APP := build/Ilot.app

test:
	swift test $(TESTFLAGS) $(if $(FILTER),--filter $(FILTER),)

build:
	swift build

# Réécrit Playbooks/*.md d'après les playbooks fournis par le code.
playbooks:
	ILOT_WRITE_GALLERY=1 swift test $(TESTFLAGS) --filter PlaybookGallery

run: build
	ILOT_CATALOGUE=$(CURDIR)/Catalogue .build/debug/Ilot

app:
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	cp .build/release/Ilot $(APP)/Contents/MacOS/Ilot
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	cp Resources/AppIcon.icns $(APP)/Contents/Resources/AppIcon.icns
	# Les fiches du catalogue voyagent dans l'app : aucune lecture réseau.
	cp -R Catalogue $(APP)/Contents/Resources/Catalogue
	codesign --force --sign - $(APP)

install: app
	mkdir -p ~/Applications && rm -rf ~/Applications/Ilot.app && cp -R $(APP) ~/Applications/

# Redessine l'icône d'après Resources/Logo/make-icon.swift.
icon:
	rm -rf build/icon && mkdir -p build/icon
	swift Resources/Logo/make-icon.swift sombre build/icon
	iconutil -c icns build/icon/AppIcon-sombre.iconset -o Resources/AppIcon.icns

.PHONY: test build playbooks run app install icon
