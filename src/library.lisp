;;;; library.lisp -- locating and opening the shared library

(in-package #:libsixel/ffi)

(defvar *libsixel-library-env-var* "LIBSIXEL_LIBRARY"
  "Name of the environment variable that, when set, gives the exact path of
the libsixel shared library to open, bypassing the search below.")

;;; dlopen on macOS does not search Homebrew's prefixes, so they are listed
;;; explicitly after the bare name (which honours DYLD_LIBRARY_PATH).
(cffi:define-foreign-library libsixel
  (:darwin (:or "libsixel.1.dylib"
                "/opt/homebrew/lib/libsixel.1.dylib"
                "/usr/local/lib/libsixel.1.dylib"
                "/opt/local/lib/libsixel.1.dylib"
                "libsixel.dylib"))
  (:unix (:or "libsixel.so.1" "libsixel.so"))
  (:windows (:or "libsixel-1.dll" "libsixel.dll"))
  (t (:default "libsixel")))

(defun load-libsixel ()
  "Open libsixel, honouring LIBSIXEL_LIBRARY if it is set."
  (let ((override (uiop:getenv *libsixel-library-env-var*)))
    (if (and override (plusp (length override)))
        (cffi:load-foreign-library override)
        (cffi:load-foreign-library 'libsixel))))


;;; Opened at load when it is there.  A program that must also run where it
;;; is not (a dumped executable taken to another machine) does not fail to
;;; load: it calls LOAD-LIBSIXEL itself and handles the error.
(handler-case (load-libsixel)
  (cffi:load-foreign-library-error () nil))
