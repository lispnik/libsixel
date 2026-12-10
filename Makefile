# Makefile for libsixel (the Common Lisp binding).
#
# Targets:
#   make test    load the test system and run the FiveAM suite (default)
#   make deps    restore ocicl-vendored dependencies
#   make clean   remove compiled fasls, including the ASDF cache for this tree
#
# LISP overrides the Lisp used (default sbcl).  LIBSIXEL_LIBRARY pins the
# shared library that gets opened.

LISP ?= sbcl

.PHONY: all test deps clean

all: test

# RUN-TESTS returns the suite status; fiveam:run! alone would exit 0 on failure.
test:
	$(LISP) --non-interactive \
	  --eval '(asdf:load-system :libsixel/test)' \
	  --eval '(uiop:quit (if (libsixel/test:run-tests) 0 1))'

deps:
	ocicl install

clean:
	rm -rf *.fasl
	rm -rf $(HOME)/.cache/common-lisp/*/$(CURDIR)
