.PHONY: pin-actions
pin-actions: bin/ratchet
	git ls-files | grep -E '/action\.ya?ml$$' | xargs -n1 bin/ratchet pin
	git ls-files | grep -E '^\.github/workflows/[^/]+\.ya?ml$$' | xargs -n1 bin/ratchet pin

.PHONY: bin/ratchet
bin/ratchet:
	GOBIN=$(CURDIR)/bin go install github.com/sethvargo/ratchet@9ca118155b0f79464185703a50da367e111107cd  # same as v0.12.0

.PHONY: lint-actions
lint-actions: bin/actionlint
	bin/actionlint -color

.PHONY: bin/actionlint
bin/actionlint:
	GOBIN=$(CURDIR)/bin go install github.com/rhysd/actionlint/cmd/actionlint@914e7df21a07ef503a81201c76d2b11c789d3fca  # same as v1.7.12

.PHONY: clean
clean:
	rm -rf bin
