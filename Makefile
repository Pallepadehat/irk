PREFIX ?= /usr/local

.PHONY: build test install uninstall

build:
	swift build -c release

test:
	swift test

install: build
	install -d "$(PREFIX)/bin"
	install -m 755 .build/release/irk "$(PREFIX)/bin/irk"

uninstall:
	rm -f "$(PREFIX)/bin/irk"
