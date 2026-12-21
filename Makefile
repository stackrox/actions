.PHONY: pin-actions
pin-actions: bin/ratchet
	git ls-files | grep -E 'action\.ya?ml' | xargs -n1 bin/ratchet pin
	gh actions-lock

.PHONY: bin/ratchet
bin/ratchet:
	GOBIN=$(CURDIR)/bin go install github.com/sethvargo/ratchet@9ca118155b0f79464185703a50da367e111107cd  # same as v0.12.0
