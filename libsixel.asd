;;;; libsixel.asd
;;;;
;;;; Two systems.  #:libsixel is the binding: a raw CFFI layer in the
;;;; LIBSIXEL/FFI package that mirrors sixel.h one-to-one, and a Lisp layer in
;;;; the LIBSIXEL package on top of it (conditions instead of status codes,
;;;; keywords instead of #defines, Lisp streams and octet vectors instead of
;;;; callbacks and foreign buffers).  #:libsixel/test is the FiveAM suite.

(asdf:defsystem #:libsixel
  :description "Common Lisp CFFI binding to libsixel, the SIXEL encoder/decoder."
  :author "Matthew Kennedy <burnsidemk@gmail.com>"
  :maintainer "Matthew Kennedy <burnsidemk@gmail.com>"
  :license "MIT"
  :version "0.1.0"
  :homepage "https://github.com/lispnik/libsixel"
  :source-control (:git "https://github.com/lispnik/libsixel.git")
  :bug-tracker "https://github.com/lispnik/libsixel/issues"
  :depends-on (#:cffi #:uiop)
  :serial t
  :components ((:module "src"
                :serial t
                :components ((:file "package")
                             (:file "library")
                             (:file "ffi")
                             (:file "conditions")
                             (:file "enums")
                             (:file "memory")
                             (:file "output")
                             (:file "dither")
                             (:file "codec")
                             (:file "image")
                             (:file "encoder"))))
  :in-order-to ((asdf:test-op (asdf:test-op #:libsixel/test))))

(asdf:defsystem #:libsixel/test
  :description "FiveAM tests for libsixel."
  :author "Matthew Kennedy <burnsidemk@gmail.com>"
  :license "MIT"
  :depends-on (#:libsixel #:fiveam)
  :serial t
  :components ((:module "test"
                :serial t
                :components ((:file "package")
                             (:file "tests"))))
  :perform (asdf:test-op (o c)
             (unless (uiop:symbol-call '#:libsixel/test '#:run-tests)
               (error "libsixel tests failed"))))
