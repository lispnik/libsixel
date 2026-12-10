;;;; encoder.lisp -- sixel_encoder_t and sixel_decoder_t, the img2sixel and
;;;; sixel2png engines

(in-package #:libsixel)

;;; Option keywords for sixel_encoder_setopt and sixel_decoder_setopt, named
;;; after img2sixel's long options.  The encoder and decoder assign different
;;; meanings to the same letter (#\i is --invert for one, --input for the
;;; other), hence two tables.

(defparameter +encoder-options+
  '((:outfile . #\o) (:7bit-mode . #\7) (:8bit-mode . #\8)
    (:gri-limit . #\R) (:colors . #\p) (:mapfile . #\m)
    (:monochrome . #\e) (:high-color . #\I) (:builtin-palette . #\b)
    (:diffusion . #\d) (:find-largest . #\f) (:select-color . #\s)
    (:crop . #\c) (:width . #\w) (:height . #\h) (:resampling . #\r)
    (:quality . #\q) (:loop-control . #\l) (:palette-type . #\t)
    (:bgcolor . #\B) (:insecure . #\k) (:invert . #\i) (:use-macro . #\u)
    (:macro-number . #\n) (:ignore-delay . #\g) (:verbose . #\v)
    (:static . #\S) (:penetrate . #\P) (:encode-policy . #\E)
    (:complexion-score . #\C) (:pipe-mode . #\D)))

(defparameter +decoder-options+
  '((:input . #\i) (:output . #\o)))

(defun option-code (option table what)
  (char-code
   (etypecase option
     (character option)
     (keyword (or (cdr (assoc option table))
                  (error "Unknown ~A option ~S; expected one of ~{~S~^ ~}."
                         what option (mapcar #'car table)))))))

(defun option-argument (value)
  "img2sixel-style argument string for VALUE.  T means a flag with no
argument; keywords are downcased with - turned into _ (:a-dither ->
\"a_dither\"); pathnames become native namestrings."
  (etypecase value
    ((eql t) "")
    (string value)
    (keyword (substitute #\_ #\- (string-downcase (symbol-name value))))
    (pathname (uiop:native-namestring (merge-pathnames value)))
    (integer (princ-to-string value))))

;;; Encoder

(defclass encoder ()
  ((pointer :initarg :pointer :accessor encoder-pointer))
  (:documentation "A libsixel encoder: the whole img2sixel pipeline (load,
crop, scale, quantize, encode) behind a set of string options."))

(defun encoder-set-option (encoder option &optional (value t))
  "Set OPTION on ENCODER, as with the img2sixel command-line flag of the same
name.  OPTION is a keyword such as :COLORS, :WIDTH or :DIFFUSION (or the
option character itself); VALUE is a string, integer, keyword, pathname, or
T for a flag that takes no argument.  E.g.
  (encoder-set-option e :width 200)  (encoder-set-option e :diffusion :fs)"
  (check-status (ffi:sixel-encoder-setopt
                 (encoder-pointer encoder)
                 (option-code option +encoder-options+ "encoder")
                 (option-argument value))
                'sixel-encoder-setopt)
  encoder)

(defun make-encoder (&rest options &key &allow-other-keys)
  "Create an ENCODER and apply OPTIONS, a plist of ENCODER-SET-OPTION
arguments.  By default it writes to the process's standard output file
descriptor -- not *STANDARD-OUTPUT* -- so pass :OUTFILE, or use
ENCODE-FILE-TO-STRING.  Free with FREE-ENCODER or use WITH-ENCODER."
  (let ((encoder (make-instance 'encoder :pointer nil)))
    (cffi:with-foreign-object (pp :pointer)
      (check-status (ffi:sixel-encoder-new pp (cffi:null-pointer))
                    'sixel-encoder-new)
      (setf (encoder-pointer encoder) (cffi:mem-ref pp :pointer)))
    (handler-bind ((error (lambda (e) (declare (ignore e))
                            (free-encoder encoder))))
      (loop for (k v) on options by #'cddr
            do (encoder-set-option encoder k v)))
    encoder))

(defun free-encoder (encoder)
  "Release ENCODER's reference to the foreign object.  Idempotent."
  (when (encoder-pointer encoder)
    (ffi:sixel-encoder-unref (encoder-pointer encoder))
    (setf (encoder-pointer encoder) nil))
  nil)

(defmacro with-encoder ((var &rest options) &body body)
  "Bind VAR to (MAKE-ENCODER . OPTIONS) for BODY, freeing it afterwards."
  `(let ((,var (make-encoder ,@options)))
     (unwind-protect (progn ,@body)
       (free-encoder ,var))))

(defun encode-file (encoder pathname)
  "Encode the image file PATHNAME with ENCODER, writing to wherever its
:OUTFILE option points (standard output by default)."
  (check-status (ffi:sixel-encoder-encode
                 (encoder-pointer encoder)
                 (uiop:native-namestring (merge-pathnames pathname)))
                'sixel-encoder-encode)
  (values))

(defun encode-file-to-string (pathname &rest options &key &allow-other-keys)
  "Encode the image file PATHNAME to a SIXEL string, using a fresh encoder
configured with OPTIONS (see ENCODER-SET-OPTION).  The encoder can only write
to a file descriptor, so this goes through a temporary file."
  (uiop:with-temporary-file (:pathname tmp :type "six")
    (with-encoder (e)
      (encoder-set-option e :outfile tmp)
      (loop for (k v) on options by #'cddr
            do (encoder-set-option e k v))
      (encode-file e pathname))
    ;; Latin-1 so 8-bit controls (:8bit-mode) come back as single characters.
    (uiop:read-file-string tmp :external-format :latin-1)))

;;; Decoder

(defclass decoder ()
  ((pointer :initarg :pointer :accessor decoder-pointer))
  (:documentation "A libsixel decoder: reads a SIXEL file and writes PNG."))

(defun decoder-set-option (decoder option value)
  "Set OPTION (:INPUT or :OUTPUT) on DECODER to VALUE, a pathname or string."
  (check-status (ffi:sixel-decoder-setopt
                 (decoder-pointer decoder)
                 (option-code option +decoder-options+ "decoder")
                 (option-argument value))
                'sixel-decoder-setopt)
  decoder)

(defun make-decoder (&rest options &key &allow-other-keys)
  "Create a DECODER and apply OPTIONS (:INPUT and/or :OUTPUT)."
  (let ((decoder (make-instance 'decoder :pointer nil)))
    (cffi:with-foreign-object (pp :pointer)
      (check-status (ffi:sixel-decoder-new pp (cffi:null-pointer))
                    'sixel-decoder-new)
      (setf (decoder-pointer decoder) (cffi:mem-ref pp :pointer)))
    (handler-bind ((error (lambda (e) (declare (ignore e))
                            (free-decoder decoder))))
      (loop for (k v) on options by #'cddr
            do (decoder-set-option decoder k v)))
    decoder))

(defun free-decoder (decoder)
  "Release DECODER's reference to the foreign object.  Idempotent."
  (when (decoder-pointer decoder)
    (ffi:sixel-decoder-unref (decoder-pointer decoder))
    (setf (decoder-pointer decoder) nil))
  nil)

(defmacro with-decoder ((var &rest options) &body body)
  "Bind VAR to (MAKE-DECODER . OPTIONS) for BODY, freeing it afterwards."
  `(let ((,var (make-decoder ,@options)))
     (unwind-protect (progn ,@body)
       (free-decoder ,var))))

(defun decode-file (input output)
  "Decode the SIXEL file INPUT and write it to OUTPUT as PNG."
  (with-decoder (d :input input :output output)
    (check-status (ffi:sixel-decoder-decode (decoder-pointer d))
                  'sixel-decoder-decode))
  output)
