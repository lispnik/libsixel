;;;; dither.lisp -- sixel_dither_t: palette construction and diffusion

(in-package #:libsixel)

(defclass dither ()
  ((pointer :initarg :pointer :accessor dither-pointer)
   (builtin :initarg :builtin :initform nil :reader dither-builtin))
  (:documentation "A libsixel dither context: a palette plus the settings used
to map pixels onto it."))

(defun set-dither-options (dither &key (diffusion nil diffusion-p)
                                       (pixelformat nil pixelformat-p)
                                       (transparent nil transparent-p)
                                       (complexion-score nil complexion-p)
                                       (body-only nil body-only-p)
                                       (optimize-palette nil optimize-p))
  "Change settings on DITHER; options not supplied are left alone.

DIFFUSION is :AUTO, :NONE, :ATKINSON, :FS, :JAJUNI, :STUCKI, :BURKES,
:A-DITHER or :X-DITHER.  PIXELFORMAT is the format of the pixels later given
to ENCODE.  TRANSPARENT is a palette index to treat as transparent.
BODY-ONLY omits the palette definitions from the output.  OPTIMIZE-PALETTE
true lets libsixel drop unused palette entries."
  (let ((p (dither-pointer dither)))
    (when diffusion-p
      (ffi:sixel-dither-set-diffusion-type p (diffuse-value diffusion)))
    (when pixelformat-p
      (ffi:sixel-dither-set-pixelformat p (pixelformat-value pixelformat)))
    (when transparent-p
      (ffi:sixel-dither-set-transparent p transparent))
    (when complexion-p
      (ffi:sixel-dither-set-complexion-score p complexion-score))
    (when body-only-p
      (ffi:sixel-dither-set-body-only p (if body-only 1 0)))
    (when optimize-p
      ;; The C flag is inverted relative to its name: 0 means optimise.
      (ffi:sixel-dither-set-optimize-palette p (if optimize-palette 0 1))))
  dither)

(defun make-dither (&key (colors 256) pixels width height
                         (pixelformat :rgb888) (largest :auto)
                         (rep :auto) (quality :auto)
                         (diffusion nil diffusion-p))
  "Create a dither with room for COLORS palette entries (2..256).

If PIXELS, WIDTH and HEIGHT are given the palette is computed from that
image now (median cut, using LARGEST, REP and QUALITY); otherwise it must be
set up before use.  Free with FREE-DITHER or use WITH-DITHER."
  (let ((dither (make-instance 'dither :pointer nil)))
    (cffi:with-foreign-object (pp :pointer)
      (check-status (ffi:sixel-dither-new pp colors (cffi:null-pointer))
                    'sixel-dither-new)
      (setf (dither-pointer dither) (cffi:mem-ref pp :pointer)))
    (handler-bind ((error (lambda (e) (declare (ignore e)) (free-dither dither))))
      (when pixels
        (assert (and width height) () "PIXELS needs WIDTH and HEIGHT.")
        (with-foreign-octets (p pixels)
          (check-status (ffi:sixel-dither-initialize
                         (dither-pointer dither) p width height
                         (pixelformat-value pixelformat)
                         (largest-value largest) (rep-value rep)
                         (quality-value quality))
                        'sixel-dither-initialize)))
      (when diffusion-p
        (set-dither-options dither :diffusion diffusion)))
    dither))

(defun builtin-dither (name)
  "Return a new dither using built-in palette NAME: :MONO-DARK, :MONO-LIGHT,
:XTERM16, :XTERM256, :VT340-MONO, :VT340-COLOR, :G1, :G2, :G4 or :G8."
  (let ((p (ffi:sixel-dither-get (builtin-value name))))
    (when (cffi:null-pointer-p p)
      (check-status ffi:+sixel-bad-argument+ 'sixel-dither-get))
    (make-instance 'dither :pointer p :builtin name)))

(defun free-dither (dither)
  "Release DITHER's reference to the foreign object.  Idempotent."
  (when (dither-pointer dither)
    (ffi:sixel-dither-unref (dither-pointer dither))
    (setf (dither-pointer dither) nil))
  nil)

(defmacro with-dither ((var &rest args) &body body)
  "Bind VAR to a dither for BODY, freeing it afterwards.
  (with-dither (d :builtin :xterm256) ...)        ; BUILTIN-DITHER
  (with-dither (d :colors 16 :pixels px ...) ...)  ; MAKE-DITHER"
  `(let ((,var ,(if (eq (first args) :builtin)
                    (progn
                      (assert (= 2 (length args)) ()
                              "WITH-DITHER :BUILTIN takes just a palette name.")
                      `(builtin-dither ,(second args)))
                    `(make-dither ,@args))))
     (unwind-protect (progn ,@body)
       (free-dither ,var))))

(defun dither-ncolors (dither)
  "Number of colors in DITHER's palette."
  (ffi:sixel-dither-get-num-of-palette-colors (dither-pointer dither)))

(defun dither-histogram-colors (dither)
  "Number of distinct colors seen in the image the palette was built from."
  (ffi:sixel-dither-get-num-of-histogram-colors (dither-pointer dither)))

(defun dither-palette (dither)
  "DITHER's palette as an octet vector of R G B triples."
  (foreign-octets (ffi:sixel-dither-get-palette (dither-pointer dither))
                  (* 3 (dither-ncolors dither))))

(defun (setf dither-palette) (palette dither)
  "Replace DITHER's palette with PALETTE, a vector of R G B triples.  Its
length must be 3 x (DITHER-NCOLORS DITHER).  Built-in dithers cannot be
changed: libsixel points them at its read-only static tables, and writing
there would fault."
  (when (dither-builtin dither)
    (error "Dither ~S uses libsixel's read-only built-in palette ~S; make one ~
            with MAKE-DITHER and set its palette instead."
           dither (dither-builtin dither)))
  (let ((need (* 3 (dither-ncolors dither))))
    (assert (= (length palette) need) ()
            "Palette has ~D bytes; this dither needs exactly ~D."
            (length palette) need)
    (with-foreign-octets (p palette)
      (ffi:sixel-dither-set-palette (dither-pointer dither) p)))
  palette)
