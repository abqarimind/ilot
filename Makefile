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
	.build/debug/Ilot

app:
	swift build -c release
	rm -rf $(APP) && mkdir -p $(APP)/Contents/MacOS
	cp .build/release/Ilot $(APP)/Contents/MacOS/Ilot
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	codesign --force --sign - $(APP)

install: app
	mkdir -p ~/Applications && rm -rf ~/Applications/Ilot.app && cp -R $(APP) ~/Applications/

.PHONY: test build playbooks run app install
