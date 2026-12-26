PREFIX ?= /usr/local

.PHONY: build test dist install uninstall

build:
	swift build -c release

test:
	swift test

# Universal binary for releases. Needs full Xcode.
dist:
	swift build -c release --arch arm64 --arch x86_64
	mkdir -p dist
	cp "$$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/irk" dist/irk
	strip -x dist/irk
	codesign --force --sign - dist/irk
	cd dist && shasum -a 256 irk > irk.sha256

install: build
	install -d "$(PREFIX)/bin"
	install -m 755 .build/release/irk "$(PREFIX)/bin/irk"

uninstall:
	rm -f "$(PREFIX)/bin/irk"
