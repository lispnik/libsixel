;;;; image.lisp -- the image-file and pixel helpers (sixel_helper_*)

(in-package #:libsixel)

(defstruct (frame (:constructor %make-frame))
  "One decoded image (or one frame of an animation), copied into Lisp."
  (pixels nil :type octets)
  (palette nil :type (or null octets))
  (width 0 :type fixnum)
  (height 0 :type fixnum)
  (ncolors -1 :type fixnum)
  (pixelformat :rgb888)
  (transparent -1 :type fixnum)
  (multiframe-p nil)
  (delay 0 :type fixnum)
  (number 0 :type fixnum)
  (loop-count 0 :type fixnum))

(defun copy-foreign-frame (f)
  "Copy libsixel frame F into a FRAME.  libsixel reuses one frame object
across the frames of an animation, so nothing may be kept by reference."
  (let* ((w (ffi:sixel-frame-get-width f))
         (h (ffi:sixel-frame-get-height f))
         (fmt (ffi:sixel-frame-get-pixelformat f))
         (n (ffi:sixel-frame-get-ncolors f))
         (pal (ffi:sixel-frame-get-palette f)))
    (%make-frame
     :pixels (foreign-octets (ffi:sixel-frame-get-pixels f)
                             (pixel-bytes fmt w h))
     :palette (if (or (cffi:null-pointer-p pal) (<= n 0))
                  nil
                  (foreign-octets pal (* 3 n)))
     :width w :height h :ncolors n
     :pixelformat (pixelformat-keyword fmt)
     :transparent (ffi:sixel-frame-get-transparent f)
     :multiframe-p (/= 0 (ffi:sixel-frame-get-multiframe f))
     :delay (ffi:sixel-frame-get-delay f)
     :number (ffi:sixel-frame-get-frame-no f)
     :loop-count (ffi:sixel-frame-get-loop-no f))))

(defclass load-context (callback-state)
  ((frames :initform '() :accessor load-frames)
   (fn :initarg :fn :reader load-fn)))

(cffi:defcallback %load-callback ffi:sixel-status
    ((frame :pointer) (context :pointer))
  (let ((ctx (registered context)))
    (if (null ctx)
        ffi:+sixel-false+
        (with-callback-guard (ctx ffi:+sixel-false+)
          (let ((f (copy-foreign-frame frame)))
            (if (load-fn ctx)
                (funcall (load-fn ctx) f)
                (push f (load-frames ctx))))
          ffi:+sixel-ok+))))

(defmacro with-allocator ((var) &body body)
  "Bind VAR to a fresh default libsixel allocator for BODY."
  (let ((pp (gensym "PP")))
    `(cffi:with-foreign-object (,pp :pointer)
       (check-status (ffi:sixel-allocator-new ,pp (cffi:null-pointer)
                                              (cffi:null-pointer)
                                              (cffi:null-pointer)
                                              (cffi:null-pointer))
                     'sixel-allocator-new)
       (let ((,var (cffi:mem-ref ,pp :pointer)))
         (unwind-protect (progn ,@body)
           (ffi:sixel-allocator-unref ,var))))))

(defun load-image (pathname &key static use-palette (colors 256) bgcolor
                                 (loop-control :auto) function)
  "Load the image file PATHNAME (PNG, JPEG, GIF, BMP, PNM, ... -- whatever
this libsixel was built to read; a SIXEL file also works).

Returns a list of FRAMEs in file order -- more than one for an animated GIF
unless STATIC is true.  If FUNCTION is given it is called with each FRAME as
it is decoded instead, and NIL is returned.

USE-PALETTE asks for paletted (:PAL8) pixels with at most COLORS entries
where the source allows it; otherwise pixels are usually :RGB888.  BGCOLOR,
a sequence of three octets, replaces transparency."
  (let ((ctx (make-instance 'load-context :fn function)))
    (with-registered (priv ctx)
      (with-allocator (alloc)
        (flet ((call (bg)
                 (let ((status (ffi:sixel-helper-load-image-file
                                (namestring (truename pathname))
                                (if static 1 0) (if use-palette 1 0) colors
                                bg (loop-control-value loop-control)
                                (cffi:callback %load-callback)
                                0 (cffi:null-pointer) priv alloc)))
                   (resignal-pending ctx)
                   (check-status status 'sixel-helper-load-image-file))))
          (if bgcolor
              (with-foreign-octets (bg bgcolor) (call bg))
              (call (cffi:null-pointer))))))
    (if function nil (nreverse (load-frames ctx)))))

(defun write-image (pathname pixels width height
                    &key (pixelformat :rgb888) palette (format :png))
  "Write PIXELS, a WIDTH x HEIGHT image in PIXELFORMAT, to PATHNAME.
PALETTE (R G B triples) is required for palette formats.  libsixel can only
write :PNG."
  (with-allocator (alloc)
    (with-foreign-octets (p pixels)
      (flet ((call (pal)
               (check-status (ffi:sixel-helper-write-image-file
                              p width height pal
                              (pixelformat-value pixelformat)
                              (uiop:native-namestring
                               (merge-pathnames pathname))
                              (image-format-value format) alloc)
                             'sixel-helper-write-image-file)))
        (if palette
            (with-foreign-octets (pal palette) (call pal))
            (call (cffi:null-pointer))))))
  pathname)

(defun normalize-pixels (pixels width height pixelformat)
  "Convert PIXELS to libsixel's canonical form for PIXELFORMAT: :RGB888 for
color and gray+alpha formats, :G8 for grayscale, :PAL8 for palette formats.
Returns the new octet vector and the resulting pixelformat keyword."
  (cffi:with-foreign-object (pfmt :int)
    (let ((size (* width height 3)))
      (cffi:with-foreign-pointer (dst (max 1 size))
        (with-foreign-octets (src pixels)
          (check-status (ffi:sixel-helper-normalize-pixelformat
                         dst pfmt src (pixelformat-value pixelformat)
                         width height)
                        'sixel-helper-normalize-pixelformat))
        (let ((fmt (cffi:mem-ref pfmt :int)))
          (values (foreign-octets dst (pixel-bytes fmt width height))
                  (pixelformat-keyword fmt)))))))

(defun scale-image (pixels width height new-width new-height
                    &key (pixelformat :rgb888) (resampling :bilinear))
  "Resize PIXELS from WIDTH x HEIGHT to NEW-WIDTH x NEW-HEIGHT.  The result is
always :RGB888 (input in other color formats is converted first; palette
formats are not supported).  Returns the new octet vector."
  (multiple-value-bind (src fmt)
      (if (eql (pixelformat-value pixelformat) (pixelformat-value :rgb888))
          (values pixels :rgb888)
          (normalize-pixels pixels width height pixelformat))
    (unless (eq fmt :rgb888)
      (error "SCALE-IMAGE cannot resample ~S pixels." pixelformat))
    (let ((size (* new-width new-height 3)))
      (with-allocator (alloc)
        (cffi:with-foreign-pointer (dst (max 1 size))
          (with-foreign-octets (s src)
            (check-status (ffi:sixel-helper-scale-image
                           dst s width height (pixelformat-value :rgb888)
                           new-width new-height
                           (resampling-value resampling) alloc)
                          'sixel-helper-scale-image))
          (foreign-octets dst size))))))
