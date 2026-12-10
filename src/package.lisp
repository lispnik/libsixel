;;;; package.lisp

(defpackage #:libsixel/ffi
  (:use #:cl)
  (:documentation
   "Raw CFFI declarations for every public function in sixel.h.  Names are the
C names with underscores turned into hyphens; arguments and return values are
untranslated (pointers, ints, SIXELSTATUS codes).  Deprecated entry points are
omitted.  Use the LIBSIXEL package unless you need exactly the C API.")
  (:export
   ;; library
   #:libsixel #:load-libsixel #:*libsixel-library-env-var*
   ;; status codes
   #:+sixel-ok+ #:+sixel-false+ #:+sixel-runtime-error+ #:+sixel-logic-error+
   #:+sixel-feature-error+ #:+sixel-libc-error+ #:+sixel-curl-error+
   #:+sixel-jpeg-error+ #:+sixel-png-error+ #:+sixel-gdk-error+
   #:+sixel-gd-error+ #:+sixel-stbi-error+ #:+sixel-stbiw-error+
   #:+sixel-interrupted+ #:+sixel-bad-allocation+ #:+sixel-bad-argument+
   #:+sixel-bad-input+ #:+sixel-bad-integer-overflow+
   #:+sixel-not-implemented+
   #:sixel-succeeded #:sixel-failed
   #:+sixel-palette-min+ #:+sixel-palette-max+
   #:+sixel-width-limit+ #:+sixel-height-limit+
   ;; types
   #:sixel-status
   ;; allocator
   #:sixel-allocator-new #:sixel-allocator-ref #:sixel-allocator-unref
   #:sixel-allocator-malloc #:sixel-allocator-calloc
   #:sixel-allocator-realloc #:sixel-allocator-free
   ;; output
   #:sixel-output-new #:sixel-output-destroy #:sixel-output-ref
   #:sixel-output-unref #:sixel-output-get-8bit-availability
   #:sixel-output-set-8bit-availability #:sixel-output-set-gri-arg-limit
   #:sixel-output-set-penetrate-multiplexer
   #:sixel-output-set-skip-dcs-envelope #:sixel-output-set-palette-type
   #:sixel-output-set-encode-policy
   ;; dither
   #:sixel-dither-new #:sixel-dither-get #:sixel-dither-destroy
   #:sixel-dither-ref #:sixel-dither-unref #:sixel-dither-initialize
   #:sixel-dither-set-diffusion-type #:sixel-dither-get-num-of-palette-colors
   #:sixel-dither-get-num-of-histogram-colors #:sixel-dither-get-palette
   #:sixel-dither-set-palette #:sixel-dither-set-complexion-score
   #:sixel-dither-set-body-only #:sixel-dither-set-optimize-palette
   #:sixel-dither-set-pixelformat #:sixel-dither-set-transparent
   ;; codec
   #:sixel-encode #:sixel-decode-raw
   ;; helpers
   #:sixel-helper-set-additional-message
   #:sixel-helper-get-additional-message #:sixel-helper-format-error
   #:sixel-helper-compute-depth #:sixel-helper-normalize-pixelformat
   #:sixel-helper-scale-image #:sixel-helper-load-image-file
   #:sixel-helper-write-image-file
   ;; frame
   #:sixel-frame-new #:sixel-frame-ref #:sixel-frame-unref #:sixel-frame-init
   #:sixel-frame-get-pixels #:sixel-frame-get-palette #:sixel-frame-get-width
   #:sixel-frame-get-height #:sixel-frame-get-ncolors
   #:sixel-frame-get-pixelformat #:sixel-frame-get-transparent
   #:sixel-frame-get-multiframe #:sixel-frame-get-delay
   #:sixel-frame-get-frame-no #:sixel-frame-get-loop-no
   #:sixel-frame-strip-alpha #:sixel-frame-resize #:sixel-frame-clip
   ;; encoder
   #:sixel-encoder-new #:sixel-encoder-ref #:sixel-encoder-unref
   #:sixel-encoder-set-cancel-flag #:sixel-encoder-setopt
   #:sixel-encoder-encode #:sixel-encoder-encode-bytes
   ;; decoder
   #:sixel-decoder-new #:sixel-decoder-ref #:sixel-decoder-unref
   #:sixel-decoder-setopt #:sixel-decoder-decode))

(defpackage #:libsixel
  (:use #:cl)
  (:local-nicknames (#:ffi #:libsixel/ffi))
  (:documentation
   "Lisp interface to libsixel.  Failures are signalled as SIXEL-ERROR, enum
arguments are keywords (integers are accepted too), pixel data is
(UNSIGNED-BYTE 8) vectors, and SIXEL output goes to Lisp streams.")
  (:export
   ;; conditions
   #:sixel-error #:sixel-error-status #:sixel-error-function
   #:sixel-error-message #:check-status #:format-error
   ;; enums
   #:pixelformat-value #:pixelformat-keyword
   #:compute-depth
   ;; output
   #:output #:output-pointer #:make-output #:free-output #:with-output
   #:output-8bit-p
   ;; dither
   #:dither #:dither-pointer #:make-dither #:builtin-dither #:free-dither
   #:with-dither #:dither-palette #:dither-ncolors #:dither-histogram-colors
   #:set-dither-options
   ;; codec
   #:encode #:encode-to-string #:decode
   ;; image helpers
   #:frame #:frame-pixels #:frame-palette #:frame-width #:frame-height
   #:frame-ncolors #:frame-pixelformat #:frame-transparent
   #:frame-multiframe-p #:frame-delay #:frame-number #:frame-loop-count
   #:load-image #:write-image #:scale-image #:normalize-pixels
   ;; encoder / decoder objects
   #:encoder #:encoder-pointer #:make-encoder #:free-encoder #:with-encoder
   #:encoder-set-option #:encode-file #:encode-file-to-string
   #:decoder #:decoder-pointer #:make-decoder #:free-decoder #:with-decoder
   #:decoder-set-option #:decode-file))
