;;;; enums.lisp -- keyword <-> integer tables for sixel.h's #define families
;;;;
;;;; Every Lisp entry point that takes one of these accepts either the keyword
;;;; or the raw integer, so a value from a newer libsixel that this table does
;;;; not know about can still be passed through.

(in-package #:libsixel)

(defmacro define-enum (name doc &body pairs)
  "Define NAME-VALUE (keyword or integer -> integer) and NAME-KEYWORD
(integer -> keyword, or the integer itself if unknown)."
  (let ((table (intern (format nil "+~A-TABLE+" name)))
        (to-value (intern (format nil "~A-VALUE" name)))
        (to-keyword (intern (format nil "~A-KEYWORD" name))))
    `(progn
       (defparameter ,table ',pairs)
       (defun ,to-value (x)
         ,(format nil "Integer value of ~A X (a keyword or an integer)." doc)
         (etypecase x
           (integer x)
           (keyword (or (cdr (assoc x ,table))
                        (error "Unknown ~A ~S; expected one of ~{~S~^ ~}."
                               ,doc x (mapcar #'car ,table))))))
       (defun ,to-keyword (n)
         ,(format nil "Keyword naming ~A N, or N itself if it has no name." doc)
         (or (car (rassoc n ,table)) n)))))

(define-enum pixelformat "pixel format"
  (:rgb555 . #x01) (:rgb565 . #x02) (:rgb888 . #x03)
  (:bgr555 . #x04) (:bgr565 . #x05) (:bgr888 . #x06)
  (:argb8888 . #x10) (:rgba8888 . #x11) (:abgr8888 . #x12) (:bgra8888 . #x13)
  (:g1 . #x40) (:g2 . #x41) (:g4 . #x42) (:g8 . #x43)
  (:ag88 . #x53) (:ga88 . #x63)
  (:pal1 . #x80) (:pal2 . #x81) (:pal4 . #x82) (:pal8 . #x83))

(define-enum largest "method for finding the largest dimension"
  (:auto . 0) (:norm . 1) (:lum . 2))

(define-enum rep "method for choosing a representative color"
  (:auto . 0) (:center-box . 1) (:average-colors . 2) (:average-pixels . 3))

(define-enum diffuse "diffusion method"
  (:auto . 0) (:none . 1) (:atkinson . 2) (:fs . 3) (:jajuni . 4)
  (:stucki . 5) (:burkes . 6) (:a-dither . 7) (:x-dither . 8))

(define-enum quality "quality mode"
  (:auto . 0) (:high . 1) (:low . 2) (:full . 3) (:highcolor . 4))

(define-enum builtin "built-in palette"
  (:mono-dark . 0) (:mono-light . 1) (:xterm16 . 2) (:xterm256 . 3)
  (:vt340-mono . 4) (:vt340-color . 5)
  (:g1 . 6) (:g2 . 7) (:g4 . 8) (:g8 . 9))

(define-enum palette-type "palette type"
  (:auto . 0) (:hls . 1) (:rgb . 2))

(define-enum encode-policy "encode policy"
  (:auto . 0) (:fast . 1) (:size . 2))

(define-enum resampling "resampling method"
  (:nearest . 0) (:gaussian . 1) (:hanning . 2) (:hamming . 3)
  (:bilinear . 4) (:welsh . 5) (:bicubic . 6)
  (:lanczos2 . 7) (:lanczos3 . 8) (:lanczos4 . 9))

(define-enum image-format "image file format"
  (:gif . 0) (:png . 1) (:bmp . 2) (:jpg . 3) (:tga . 4) (:wbmp . 5)
  (:tiff . 6) (:sixel . 7) (:pnm . 8) (:gd2 . 9) (:psd . 10) (:hdr . 11))

(define-enum loop-control "loop control mode"
  (:auto . 0) (:force . 1) (:disable . 2))

(defun compute-depth (pixelformat)
  "Bytes per pixel for PIXELFORMAT as libsixel reckons it: 1 for every
grayscale and palette format (including the packed 1/2/4-bit ones), -1 if
PIXELFORMAT is unknown."
  (ffi:sixel-helper-compute-depth (pixelformat-value pixelformat)))
