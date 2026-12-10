;;;; test/package.lisp

(defpackage #:libsixel/test
  (:use #:cl #:fiveam)
  (:local-nicknames (#:sixel #:libsixel) (#:ffi #:libsixel/ffi))
  (:export #:run-tests))

(in-package #:libsixel/test)

(def-suite libsixel :description "All libsixel tests.")

(defun run-tests ()
  "Run the suite, explain failures, and return true iff everything passed.
FIVEAM:RUN! alone returns nothing a script can act on."
  (let ((results (run 'libsixel)))
    (explain! results)
    (results-status results)))
