;;;; codec.lisp -- pixels -> SIXEL (sixel_encode) and SIXEL -> pixels
;;;; (sixel_decode_raw)

(in-package #:libsixel)

(defun pixel-bytes (pixelformat width height)
  "Minimum number of bytes a WIDTH x HEIGHT image in PIXELFORMAT occupies."
  (let ((bits (case (pixelformat-keyword (pixelformat-value pixelformat))
                ((:g1 :pal1) 1)
                ((:g2 :pal2) 2)
                ((:g4 :pal4) 4)
                (t (* 8 (max 1 (compute-depth pixelformat)))))))
    (ceiling (* width height bits) 8)))

(defun %encode (pixels width height pixelformat dither output)
  (set-dither-options dither :pixelformat pixelformat)
  (with-foreign-octets (p pixels len)
    (let ((need (pixel-bytes pixelformat width height)))
      (assert (>= len need) ()
              "~D x ~D ~S pixels need ~D bytes; got ~D."
              width height pixelformat need len))
    (let ((status (ffi:sixel-encode p width height
                                    (compute-depth pixelformat)
                                    (dither-pointer dither)
                                    (output-pointer output))))
      (resignal-pending output)
      (check-status status 'sixel-encode))))

(defun encode (pixels width height
               &rest output-options
               &key (stream *standard-output*) output dither
                    (pixelformat :rgb888) (colors 256) (diffusion :auto)
                    (quality :auto) (largest :auto) (rep :auto)
               &allow-other-keys)
  "Encode PIXELS, a WIDTH x HEIGHT image in PIXELFORMAT, as SIXEL.

Output goes to OUTPUT, an OUTPUT object, if given; otherwise a temporary one
is made for STREAM using any MAKE-OUTPUT keywords in OUTPUT-OPTIONS (e.g.
:8BIT T).

DITHER, if given, supplies the palette (see MAKE-DITHER and BUILTIN-DITHER)
and is left for the caller to free.  Otherwise a palette of up to COLORS
entries is computed from PIXELS with QUALITY, LARGEST and REP, and diffused
with DIFFUSION."
  (let ((output-options
          (loop for (k v) on output-options by #'cddr
                unless (member k '(:stream :output :dither :pixelformat
                                   :colors :diffusion :quality :largest :rep))
                  append (list k v))))
    (flet ((with-the-dither (fn)
             (if dither
                 (funcall fn dither)
                 (with-dither (d :colors colors :pixels pixels
                                 :width width :height height
                                 :pixelformat pixelformat :quality quality
                                 :largest largest :rep rep
                                 :diffusion diffusion)
                   (funcall fn d)))))
      (with-the-dither
          (lambda (d)
            (if output
                (%encode pixels width height pixelformat d output)
                (let ((o (apply #'make-output stream output-options)))
                  (unwind-protect
                       (%encode pixels width height pixelformat d o)
                    (free-output o))))))))
  (values))

(defun encode-to-string (pixels width height &rest args)
  "Like ENCODE, but return the SIXEL sequence as a string."
  (with-output-to-string (s)
    (apply #'encode pixels width height :stream s args)))

(defun decode (sixel)
  "Decode SIXEL (a string or octet vector holding a SIXEL sequence).
Returns five values: an octet vector of palette indices, one per pixel,
row-major; the width; the height; the palette as an octet vector of R G B
triples; and the number of palette entries."
  (let ((bytes (if (stringp sixel)
                   (map 'octets #'char-code sixel)
                   (octets sixel))))
    (cffi:with-foreign-objects ((ppalloc :pointer) (pppixels :pointer)
                                (pppalette :pointer) (pw :int) (ph :int)
                                (pn :int))
      (check-status (ffi:sixel-allocator-new ppalloc (cffi:null-pointer)
                                             (cffi:null-pointer)
                                             (cffi:null-pointer)
                                             (cffi:null-pointer))
                    'sixel-allocator-new)
      (let ((alloc (cffi:mem-ref ppalloc :pointer)))
        (setf (cffi:mem-ref pppixels :pointer) (cffi:null-pointer)
              (cffi:mem-ref pppalette :pointer) (cffi:null-pointer))
        (unwind-protect
             (with-foreign-octets (p bytes len)
               (check-status (ffi:sixel-decode-raw p len pppixels pw ph
                                                   pppalette pn alloc)
                             'sixel-decode-raw)
               (let ((w (cffi:mem-ref pw :int))
                     (h (cffi:mem-ref ph :int))
                     (n (cffi:mem-ref pn :int)))
                 (values (foreign-octets (cffi:mem-ref pppixels :pointer)
                                         (* w h))
                         w h
                         (foreign-octets (cffi:mem-ref pppalette :pointer)
                                         (* 3 n))
                         n)))
          (let ((px (cffi:mem-ref pppixels :pointer))
                (pal (cffi:mem-ref pppalette :pointer)))
            (unless (cffi:null-pointer-p px) (ffi:sixel-allocator-free alloc px))
            (unless (cffi:null-pointer-p pal) (ffi:sixel-allocator-free alloc pal)))
          (ffi:sixel-allocator-unref alloc))))))
