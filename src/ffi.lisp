;;;; ffi.lisp -- raw declarations, one per function in sixel.h
;;;;
;;;; Every opaque handle is a plain :POINTER.  Out-parameters (T **) are
;;;; :POINTER too; callers allocate the slot.  Nothing here is variadic, so no
;;;; varargs care is needed on Darwin arm64.

(in-package #:libsixel/ffi)

;;; Status codes

(defconstant +sixel-ok+               #x0000)
(defconstant +sixel-false+            #x1000)
(defconstant +sixel-runtime-error+    (logior +sixel-false+ #x0100))
(defconstant +sixel-logic-error+      (logior +sixel-false+ #x0200))
(defconstant +sixel-feature-error+    (logior +sixel-false+ #x0300))
(defconstant +sixel-libc-error+       (logior +sixel-false+ #x0400))
(defconstant +sixel-curl-error+       (logior +sixel-false+ #x0500))
(defconstant +sixel-jpeg-error+       (logior +sixel-false+ #x0600))
(defconstant +sixel-png-error+        (logior +sixel-false+ #x0700))
(defconstant +sixel-gdk-error+        (logior +sixel-false+ #x0800))
(defconstant +sixel-gd-error+         (logior +sixel-false+ #x0900))
(defconstant +sixel-stbi-error+       (logior +sixel-false+ #x0a00))
(defconstant +sixel-stbiw-error+      (logior +sixel-false+ #x0b00))
(defconstant +sixel-interrupted+      (logior +sixel-ok+ #x0001))
(defconstant +sixel-bad-allocation+   (logior +sixel-runtime-error+ #x0001))
(defconstant +sixel-bad-argument+     (logior +sixel-runtime-error+ #x0002))
(defconstant +sixel-bad-input+        (logior +sixel-runtime-error+ #x0003))
(defconstant +sixel-bad-integer-overflow+ (logior +sixel-runtime-error+ #x0004))
(defconstant +sixel-not-implemented+  (logior +sixel-feature-error+ #x0001))

(declaim (inline sixel-succeeded sixel-failed))
(defun sixel-succeeded (status) (zerop (logand status #x1000)))
(defun sixel-failed (status) (not (zerop (logand status #x1000))))

(defconstant +sixel-palette-min+ 2)
(defconstant +sixel-palette-max+ 256)
(defconstant +sixel-width-limit+ 1000000)
(defconstant +sixel-height-limit+ 1000000)

(cffi:defctype sixel-status :int)

;;; Allocator

(cffi:defcfun "sixel_allocator_new" sixel-status
  (ppallocator :pointer) (fn-malloc :pointer) (fn-calloc :pointer)
  (fn-realloc :pointer) (fn-free :pointer))
(cffi:defcfun "sixel_allocator_ref" :void (allocator :pointer))
(cffi:defcfun "sixel_allocator_unref" :void (allocator :pointer))
(cffi:defcfun "sixel_allocator_malloc" :pointer (allocator :pointer) (n :size))
(cffi:defcfun "sixel_allocator_calloc" :pointer
  (allocator :pointer) (nelm :size) (elsize :size))
(cffi:defcfun "sixel_allocator_realloc" :pointer
  (allocator :pointer) (p :pointer) (n :size))
(cffi:defcfun "sixel_allocator_free" :void (allocator :pointer) (p :pointer))

;;; Output

(cffi:defcfun "sixel_output_new" sixel-status
  (output :pointer) (fn-write :pointer) (priv :pointer) (allocator :pointer))
(cffi:defcfun "sixel_output_destroy" :void (output :pointer))
(cffi:defcfun "sixel_output_ref" :void (output :pointer))
(cffi:defcfun "sixel_output_unref" :void (output :pointer))
(cffi:defcfun "sixel_output_get_8bit_availability" :int (output :pointer))
(cffi:defcfun "sixel_output_set_8bit_availability" :void
  (output :pointer) (availability :int))
(cffi:defcfun "sixel_output_set_gri_arg_limit" :void
  (output :pointer) (value :int))
(cffi:defcfun "sixel_output_set_penetrate_multiplexer" :void
  (output :pointer) (penetrate :int))
(cffi:defcfun "sixel_output_set_skip_dcs_envelope" :void
  (output :pointer) (skip :int))
(cffi:defcfun "sixel_output_set_palette_type" :void
  (output :pointer) (palettetype :int))
(cffi:defcfun "sixel_output_set_encode_policy" :void
  (output :pointer) (encode-policy :int))

;;; Dither

(cffi:defcfun "sixel_dither_new" sixel-status
  (ppdither :pointer) (ncolors :int) (allocator :pointer))
(cffi:defcfun "sixel_dither_get" :pointer (builtin-dither :int))
(cffi:defcfun "sixel_dither_destroy" :void (dither :pointer))
(cffi:defcfun "sixel_dither_ref" :void (dither :pointer))
(cffi:defcfun "sixel_dither_unref" :void (dither :pointer))
(cffi:defcfun "sixel_dither_initialize" sixel-status
  (dither :pointer) (data :pointer) (width :int) (height :int)
  (pixelformat :int) (method-for-largest :int) (method-for-rep :int)
  (quality-mode :int))
(cffi:defcfun "sixel_dither_set_diffusion_type" :void
  (dither :pointer) (method-for-diffuse :int))
(cffi:defcfun "sixel_dither_get_num_of_palette_colors" :int (dither :pointer))
(cffi:defcfun "sixel_dither_get_num_of_histogram_colors" :int (dither :pointer))
(cffi:defcfun "sixel_dither_get_palette" :pointer (dither :pointer))
(cffi:defcfun "sixel_dither_set_palette" :void
  (dither :pointer) (palette :pointer))
(cffi:defcfun "sixel_dither_set_complexion_score" :void
  (dither :pointer) (score :int))
(cffi:defcfun "sixel_dither_set_body_only" :void
  (dither :pointer) (bodyonly :int))
(cffi:defcfun "sixel_dither_set_optimize_palette" :void
  (dither :pointer) (do-opt :int))
(cffi:defcfun "sixel_dither_set_pixelformat" :void
  (dither :pointer) (pixelformat :int))
(cffi:defcfun "sixel_dither_set_transparent" :void
  (dither :pointer) (transparent :int))

;;; Encode / decode

(cffi:defcfun "sixel_encode" sixel-status
  (pixels :pointer) (width :int) (height :int) (depth :int)
  (dither :pointer) (context :pointer))
(cffi:defcfun "sixel_decode_raw" sixel-status
  (p :pointer) (len :int) (pixels :pointer) (pwidth :pointer)
  (pheight :pointer) (palette :pointer) (ncolors :pointer)
  (allocator :pointer))

;;; Helpers

(cffi:defcfun "sixel_helper_set_additional_message" :void (message :string))
(cffi:defcfun "sixel_helper_get_additional_message" :string)
(cffi:defcfun "sixel_helper_format_error" :string (status sixel-status))
(cffi:defcfun "sixel_helper_compute_depth" :int (pixelformat :int))
(cffi:defcfun "sixel_helper_normalize_pixelformat" sixel-status
  (dst :pointer) (dst-pixelformat :pointer) (src :pointer)
  (src-pixelformat :int) (width :int) (height :int))
(cffi:defcfun "sixel_helper_scale_image" sixel-status
  (dst :pointer) (src :pointer) (srcw :int) (srch :int) (pixelformat :int)
  (dstw :int) (dsth :int) (method-for-resampling :int) (allocator :pointer))
(cffi:defcfun "sixel_helper_load_image_file" sixel-status
  (filename :string) (fstatic :int) (fuse-palette :int) (reqcolors :int)
  (bgcolor :pointer) (loop-control :int) (fn-load :pointer) (finsecure :int)
  (cancel-flag :pointer) (context :pointer) (allocator :pointer))
(cffi:defcfun "sixel_helper_write_image_file" sixel-status
  (data :pointer) (width :int) (height :int) (palette :pointer)
  (pixelformat :int) (filename :string) (imageformat :int)
  (allocator :pointer))

;;; Frame

(cffi:defcfun "sixel_frame_new" sixel-status
  (ppframe :pointer) (allocator :pointer))
(cffi:defcfun "sixel_frame_ref" :void (frame :pointer))
(cffi:defcfun "sixel_frame_unref" :void (frame :pointer))
(cffi:defcfun "sixel_frame_init" sixel-status
  (frame :pointer) (pixels :pointer) (width :int) (height :int)
  (pixelformat :int) (palette :pointer) (ncolors :int))
(cffi:defcfun "sixel_frame_get_pixels" :pointer (frame :pointer))
(cffi:defcfun "sixel_frame_get_palette" :pointer (frame :pointer))
(cffi:defcfun "sixel_frame_get_width" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_height" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_ncolors" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_pixelformat" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_transparent" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_multiframe" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_delay" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_frame_no" :int (frame :pointer))
(cffi:defcfun "sixel_frame_get_loop_no" :int (frame :pointer))
(cffi:defcfun "sixel_frame_strip_alpha" :int
  (frame :pointer) (bgcolor :pointer))
(cffi:defcfun "sixel_frame_resize" sixel-status
  (frame :pointer) (width :int) (height :int) (method-for-resampling :int))
(cffi:defcfun "sixel_frame_clip" sixel-status
  (frame :pointer) (x :int) (y :int) (width :int) (height :int))

;;; Encoder

(cffi:defcfun "sixel_encoder_new" sixel-status
  (ppencoder :pointer) (allocator :pointer))
(cffi:defcfun "sixel_encoder_ref" :void (encoder :pointer))
(cffi:defcfun "sixel_encoder_unref" :void (encoder :pointer))
(cffi:defcfun "sixel_encoder_set_cancel_flag" sixel-status
  (encoder :pointer) (cancel-flag :pointer))
(cffi:defcfun "sixel_encoder_setopt" sixel-status
  (encoder :pointer) (arg :int) (optarg :string))
(cffi:defcfun "sixel_encoder_encode" sixel-status
  (encoder :pointer) (filename :string))
;;; Before 1.8.7-r2 this function took ownership of BYTES and PALETTE and freed
;;; them with the encoder's allocator; from 1.8.7-r2 on it copies them.  Which
;;; behaviour you get depends on the library loaded, so the Lisp layer does
;;; not wrap it.
(cffi:defcfun "sixel_encoder_encode_bytes" sixel-status
  (encoder :pointer) (bytes :pointer) (width :int) (height :int)
  (pixelformat :int) (palette :pointer) (ncolors :int))

;;; Decoder

(cffi:defcfun "sixel_decoder_new" sixel-status
  (ppdecoder :pointer) (allocator :pointer))
(cffi:defcfun "sixel_decoder_ref" :void (decoder :pointer))
(cffi:defcfun "sixel_decoder_unref" :void (decoder :pointer))
(cffi:defcfun "sixel_decoder_setopt" sixel-status
  (decoder :pointer) (arg :int) (optarg :string))
(cffi:defcfun "sixel_decoder_decode" sixel-status (decoder :pointer))
