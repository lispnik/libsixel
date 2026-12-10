;;;; output.lisp -- sixel_output_t, writing SIXEL data to a Lisp stream

(in-package #:libsixel)

(defclass output (callback-state)
  ((pointer :initarg :pointer :accessor output-pointer)
   (sink :initarg :sink :reader output-sink)
   (id :initarg :id :accessor output-id))
  (:documentation "A libsixel output context.  Bytes libsixel produces are
delivered to SINK: a binary stream, a character stream (each byte becomes the
character with that code, so 8-bit controls survive as Latin-1), or a function
of one argument that receives a fresh octet vector per chunk."))

(defun deliver (sink octets)
  (etypecase sink
    (function (funcall sink octets))
    (symbol (funcall sink octets))
    (stream
     (if (subtypep (stream-element-type sink) 'character)
         (loop for b across octets do (write-char (code-char b) sink))
         (write-sequence octets sink)))))

(cffi:defcallback %write-callback :int
    ((data :pointer) (size :int) (priv :pointer))
  (let ((output (registered priv)))
    (if (null output)
        -1
        (with-callback-guard (output -1)
          (deliver (output-sink output) (foreign-octets data size))
          size))))

(defun make-output (sink &key (8bit nil) (gri-arg-limit nil gri-p)
                           (penetrate-multiplexer nil) (skip-dcs-envelope nil)
                           (palette-type :auto) (encode-policy :auto))
  "Create an OUTPUT writing to SINK (see the OUTPUT class).  Free it with
FREE-OUTPUT, or use WITH-OUTPUT.

8BIT selects 8-bit C1 controls instead of 7-bit ESC sequences.
GRI-ARG-LIMIT limits DECGRI repeat counts to 255 (for old terminals).
PENETRATE-MULTIPLEXER wraps output in GNU Screen pass-through sequences.
SKIP-DCS-ENVELOPE omits the DCS introducer and ST terminator.
PALETTE-TYPE is :AUTO, :HLS or :RGB; ENCODE-POLICY is :AUTO, :FAST or :SIZE."
  (let* ((output (make-instance 'output :sink sink :pointer nil :id nil))
         (id (register output)))
    (setf (output-id output) id)
    (handler-bind ((error (lambda (e) (declare (ignore e)) (unregister id))))
      (cffi:with-foreign-object (pp :pointer)
        (check-status (ffi:sixel-output-new pp (cffi:callback %write-callback)
                                            (cffi:make-pointer id)
                                            (cffi:null-pointer))
                      'sixel-output-new)
        (setf (output-pointer output) (cffi:mem-ref pp :pointer))))
    (let ((p (output-pointer output)))
      (ffi:sixel-output-set-8bit-availability p (if 8bit 1 0))
      (when gri-p
        (ffi:sixel-output-set-gri-arg-limit p (if gri-arg-limit 1 0)))
      (ffi:sixel-output-set-penetrate-multiplexer
       p (if penetrate-multiplexer 1 0))
      (ffi:sixel-output-set-skip-dcs-envelope p (if skip-dcs-envelope 1 0))
      (ffi:sixel-output-set-palette-type p (palette-type-value palette-type))
      (ffi:sixel-output-set-encode-policy
       p (encode-policy-value encode-policy)))
    output))

(defun free-output (output)
  "Release OUTPUT's reference to the foreign object.  Idempotent."
  (when (output-pointer output)
    (ffi:sixel-output-unref (output-pointer output))
    (setf (output-pointer output) nil))
  (when (output-id output)
    (unregister (output-id output))
    (setf (output-id output) nil))
  nil)

(defun output-8bit-p (output)
  (= 1 (ffi:sixel-output-get-8bit-availability (output-pointer output))))

(defmacro with-output ((var sink &rest options) &body body)
  "Bind VAR to (MAKE-OUTPUT SINK . OPTIONS) for BODY, freeing it afterwards."
  `(let ((,var (make-output ,sink ,@options)))
     (unwind-protect (progn ,@body)
       (free-output ,var))))
