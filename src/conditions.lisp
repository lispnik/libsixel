;;;; conditions.lisp -- turning SIXELSTATUS into conditions

(in-package #:libsixel)

(define-condition sixel-error (error)
  ((status :initarg :status :reader sixel-error-status)
   (function :initarg :function :initform nil :reader sixel-error-function)
   (message :initarg :message :initform nil :reader sixel-error-message))
  (:report (lambda (c s)
             (format s "libsixel~@[ ~A~] failed (status #x~4,'0X): ~A"
                     (sixel-error-function c)
                     (sixel-error-status c)
                     (or (sixel-error-message c) "unknown error"))))
  (:documentation "Signalled when a libsixel call returns a failing status."))

(defun format-error (status)
  "Return libsixel's generic description of STATUS, e.g. \"runtime error\"."
  (ffi:sixel-helper-format-error status))

(defun check-status (status &optional function)
  "Signal SIXEL-ERROR if STATUS is a failure, otherwise return STATUS.
The message combines the generic description with libsixel's 'additional
message', which is where the library records the specific cause."
  (when (ffi:sixel-failed status)
    (let ((detail (ffi:sixel-helper-get-additional-message)))
      (error 'sixel-error
             :status status :function function
             :message (format nil "~A~@[: ~A~]"
                              (format-error status)
                              (and detail (plusp (length detail))
                                   (string-right-trim '(#\Newline) detail))))))
  status)
