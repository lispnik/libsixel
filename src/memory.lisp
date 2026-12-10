;;;; memory.lisp -- moving octets across the boundary, and callback plumbing

(in-package #:libsixel)

(deftype octets () '(simple-array (unsigned-byte 8) (*)))

(defun octets (sequence)
  "Coerce SEQUENCE to a fresh-or-identical simple octet vector."
  (if (typep sequence 'octets)
      sequence
      (coerce sequence 'octets)))

(defmacro with-foreign-octets ((pointer sequence &optional length) &body body)
  "Bind POINTER to a foreign copy of SEQUENCE for the extent of BODY.
LENGTH, if given, is bound to its length.  The copy is freed on exit, so
libsixel must not retain or free POINTER."
  (let ((vec (gensym "VEC")) (len (or length (gensym "LEN"))))
    `(let* ((,vec (octets ,sequence))
            (,len (length ,vec)))
       (declare (ignorable ,len))
       (cffi:with-foreign-pointer (,pointer (max 1 ,len))
         (loop for i below ,len
               do (setf (cffi:mem-aref ,pointer :uint8 i) (aref ,vec i)))
         ,@body))))

(defun foreign-octets (pointer count)
  "Copy COUNT bytes at POINTER into a new octet vector."
  (let ((v (make-array count :element-type '(unsigned-byte 8))))
    (loop for i below count
          do (setf (aref v i) (cffi:mem-aref pointer :uint8 i)))
    v))

;;; Callbacks receive an opaque void *.  We pass a small integer disguised as
;;; a pointer and look the Lisp object up here, so nothing Lisp-allocated ever
;;; has to be pinned for the duration of a foreign call.

(defvar *registry* (make-hash-table #+sbcl :synchronized #+sbcl t))
(defvar *registry-counter* 0)
(defvar *registry-lock* #+sbcl (sb-thread:make-mutex :name "libsixel registry"))

(defun register (object)
  (let ((id #+sbcl (sb-thread:with-mutex (*registry-lock*)
                     (incf *registry-counter*))
            #-sbcl (incf *registry-counter*)))
    (setf (gethash id *registry*) object)
    id))

(defun unregister (id) (remhash id *registry*))

(defun registered (pointer) (gethash (cffi:pointer-address pointer) *registry*))

(defmacro with-registered ((pointer object) &body body)
  "Register OBJECT for the extent of BODY with POINTER bound to its id as a
foreign pointer."
  (let ((id (gensym "ID")))
    `(let ((,id (register ,object)))
       (unwind-protect
            (let ((,pointer (cffi:make-pointer ,id))) ,@body)
         (unregister ,id)))))

;;; A non-local exit through C frames is undefined behaviour, so callbacks
;;; catch every error, stash it, report failure to libsixel, and the Lisp side
;;; re-signals it once the foreign call has returned.

(defclass callback-state ()
  ((pending-condition :initform nil :accessor pending-condition)))

(defmacro with-callback-guard ((state failure-value) &body body)
  `(handler-case (progn ,@body)
     (error (e)
       (unless (pending-condition ,state)
         (setf (pending-condition ,state) e))
       ,failure-value)))

(defun resignal-pending (state)
  (let ((c (pending-condition state)))
    (when c
      (setf (pending-condition state) nil)
      (error c))))
