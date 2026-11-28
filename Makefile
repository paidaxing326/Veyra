XCODEGEN ?= .tools/xcodegen/bin/xcodegen

.PHONY: generate build test clean

generate:
	$(XCODEGEN) generate

build: generate
	xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedData build

test: generate
	xcodebuild -project Veyra.xcodeproj -scheme Veyra -configuration Debug -derivedDataPath .build/DerivedData test

clean:
	rm -rf .build
