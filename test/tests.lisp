;;;; test/tests.lisp

(in-package #:libsixel/test)

(in-suite libsixel)

;;; Fixtures

(defun checkerboard (width height &key (cell 2)
                                       (a '(255 0 0)) (b '(0 0 255)))
  "A WIDTH x HEIGHT :RGB888 image alternating colors A and B in CELL-sized
squares."
  (let ((v (make-array (* width height 3) :element-type '(unsigned-byte 8))))
    (dotimes (y height v)
      (dotimes (x width)
        (let ((rgb (if (evenp (+ (floor x cell) (floor y cell))) a b))
              (i (* 3 (+ x (* y width)))))
          (setf (aref v i) (first rgb)
                (aref v (+ i 1)) (second rgb)
                (aref v (+ i 2)) (third rgb)))))))

(defun pixel-rgb (pixels palette width x y)
  "RGB list of the decoded pixel at X, Y."
  (let ((idx (aref pixels (+ x (* y width)))))
    (list (aref palette (* 3 idx))
          (aref palette (+ 1 (* 3 idx)))
          (aref palette (+ 2 (* 3 idx))))))

(defun near (rgb1 rgb2 &optional (tolerance 8))
  "SIXEL stores color in percent, so channels drift by a few units."
  (every (lambda (a b) (<= (abs (- a b)) tolerance)) rgb1 rgb2))

(defmacro with-temp-path ((var type) &body body)
  `(uiop:with-temporary-file (:pathname ,var :type ,type :keep nil)
     ,@body))

(defun dcs-p (string)
  "True if STRING is a complete 7-bit SIXEL sequence: ESC P ... q ... ESC \\."
  (and (> (length string) 4)
       (char= (char string 0) (code-char 27))
       (char= (char string 1) #\P)
       (find #\q string)
       (string= (subseq string (- (length string) 2))
                (coerce (list (code-char 27) #\\) 'string))))

;;; FFI layer

(test status-predicates
  (is (ffi:sixel-succeeded ffi:+sixel-ok+))
  (is (ffi:sixel-succeeded ffi:+sixel-interrupted+))
  (is (ffi:sixel-failed ffi:+sixel-bad-argument+))
  (is (= #x1102 ffi:+sixel-bad-argument+)))

(test format-error-describes-status
  (is (stringp (sixel:format-error ffi:+sixel-bad-input+)))
  (is (search "input" (string-downcase
                       (sixel:format-error ffi:+sixel-bad-input+)))))

(test compute-depth
  (is (= 3 (sixel:compute-depth :rgb888)))
  (is (= 4 (sixel:compute-depth :rgba8888)))
  (is (= 2 (sixel:compute-depth :rgb565)))
  (is (= 1 (sixel:compute-depth :pal8)))
  (is (= 3 (sixel:compute-depth 3)) "integers pass through"))

(test enums-round-trip
  (is (= #x83 (sixel:pixelformat-value :pal8)))
  (is (eq :pal8 (sixel:pixelformat-keyword #x83)))
  (is (= 999 (sixel:pixelformat-keyword 999)) "unknown values pass through")
  (signals error (sixel:pixelformat-value :no-such-format)))

;;; Conditions

(test bad-status-signals-sixel-error
  (handler-case (progn (sixel:check-status ffi:+sixel-bad-argument+ 'foo)
                       (fail "no error signalled"))
    (sixel:sixel-error (e)
      (is (= ffi:+sixel-bad-argument+ (sixel:sixel-error-status e)))
      (is (eq 'foo (sixel:sixel-error-function e)))
      (is (stringp (princ-to-string e))))))

(test too-many-colors-is-an-error
  (signals sixel:sixel-error (sixel:make-dither :colors 1000)))

(test ok-status-returns-status
  (is (= 0 (sixel:check-status ffi:+sixel-ok+))))

;;; Dither

(test dither-from-image
  (let ((px (checkerboard 8 8)))
    (sixel:with-dither (d :colors 16 :pixels px :width 8 :height 8)
      (is (<= 2 (sixel:dither-ncolors d) 16))
      (is (= 2 (sixel:dither-histogram-colors d)))
      (is (= (* 3 (sixel:dither-ncolors d))
             (length (sixel:dither-palette d)))))))

(test builtin-dither
  (sixel:with-dither (d :builtin :xterm16)
    (is (= 16 (sixel:dither-ncolors d)))
    (is (= 48 (length (sixel:dither-palette d)))))
  (sixel:with-dither (d :builtin :mono-dark)
    (is (= 2 (sixel:dither-ncolors d)))))

(test set-dither-palette
  (sixel:with-dither (d :colors 2)
    (setf (sixel:dither-palette d) #(10 20 30 200 210 220))
    (is (equalp #(10 20 30 200 210 220) (sixel:dither-palette d)))
    (signals error (setf (sixel:dither-palette d) #(1 2 3)))))

(test builtin-palette-is-read-only
  ;; libsixel aliases built-in dithers to static const tables; writing one
  ;; would be a memory fault, so the binding refuses.
  (sixel:with-dither (d :builtin :g1)
    (signals error (setf (sixel:dither-palette d) #(1 2 3 4 5 6)))))

(test encode-with-custom-palette
  (sixel:with-dither (d :colors 2)
    (setf (sixel:dither-palette d) #(255 0 0 0 0 255))
    (multiple-value-bind (pixels w h palette)
        (sixel:decode (sixel:encode-to-string (checkerboard 4 6) 4 6
                                              :dither d))
      (declare (ignore h))
      (is (near '(255 0 0) (pixel-rgb pixels palette w 0 0)))
      (is (near '(0 0 255) (pixel-rgb pixels palette w 2 0))))))

(test free-is-idempotent
  (let ((d (sixel:make-dither :colors 4)))
    (sixel:free-dither d)
    (finishes (sixel:free-dither d))))

;;; Encode / decode

(test encode-produces-sixel
  (let ((s (sixel:encode-to-string (checkerboard 6 12) 6 12 :colors 4)))
    (is (dcs-p s))
    (is (find #\# s) "palette definitions present")))

(test encode-decode-round-trip
  (let* ((w 10) (h 12)
         (s (sixel:encode-to-string (checkerboard w h :cell 5) w h
                                    :colors 2 :diffusion :none)))
    (multiple-value-bind (pixels dw dh palette ncolors) (sixel:decode s)
      (is (= w dw))
      (is (= h dh))
      (is (>= ncolors 2))
      (is (= (* w h) (length pixels)))
      (is (= (* 3 ncolors) (length palette)))
      (is (near '(255 0 0) (pixel-rgb pixels palette w 0 0)))
      (is (near '(0 0 255) (pixel-rgb pixels palette w 5 0)))
      (is (near '(0 0 255) (pixel-rgb pixels palette w 0 5)))
      (is (near '(255 0 0) (pixel-rgb pixels palette w 5 5))))))

(test encode-to-binary-stream-and-function
  (let* ((px (checkerboard 4 6))
         (chunks '()))
    (sixel:encode px 4 6 :stream (lambda (octets) (push octets chunks)))
    (is (plusp (length chunks)))
    (is (every (lambda (c) (typep c '(simple-array (unsigned-byte 8) (*))))
               chunks))
    (let ((bytes (apply #'concatenate '(vector (unsigned-byte 8))
                        (reverse chunks))))
      (is (= 27 (aref bytes 0))))))

(test encode-with-explicit-output-and-builtin-dither
  (let ((s (with-output-to-string (out)
             (sixel:with-output (o out)
               (sixel:with-dither (d :builtin :xterm256)
                 (sixel:encode (checkerboard 4 6) 4 6 :output o :dither d))))))
    (is (dcs-p s))))

(test encode-8bit-uses-c1-controls
  (let ((s (sixel:encode-to-string (checkerboard 4 6) 4 6 :8bit t)))
    (is (= #x90 (char-code (char s 0))) "DCS as a single C1 byte")
    (is (= #x9c (char-code (char s (1- (length s))))) "ST as a single C1 byte")))

(test encode-skip-dcs-envelope
  (let ((s (sixel:encode-to-string (checkerboard 4 6) 4 6
                                   :skip-dcs-envelope t)))
    (is (not (find (code-char 27) s)))))

(test encode-rgba-input
  (let* ((w 4) (h 6)
         (px (make-array (* w h 4) :element-type '(unsigned-byte 8)
                                   :initial-element 255)))
    (is (dcs-p (sixel:encode-to-string px w h :pixelformat :rgba8888)))))

(test encode-rejects-short-buffer
  (signals error (sixel:encode-to-string (make-array 5 :element-type
                                                     '(unsigned-byte 8))
                                         4 4)))

(define-condition boom (error) ())

(test error-in-write-callback-is-resignalled
  (signals boom
    (sixel:encode (checkerboard 4 6) 4 6
                  :stream (lambda (octets)
                            (declare (ignore octets))
                            (error 'boom)))))

(test decode-garbage-is-empty-or-error
  ;; libsixel is lenient: input with no sixel data decodes to a tiny image
  ;; rather than failing.  Either outcome is acceptable; crashing is not.
  (finishes
    (handler-case (sixel:decode "not a sixel at all")
      (sixel:sixel-error () nil))))

;;; Image helpers

(test write-and-load-png
  (with-temp-path (png "png")
    (sixel:write-image png (checkerboard 8 4) 8 4)
    (let ((frames (sixel:load-image png)))
      (is (= 1 (length frames)))
      (let ((f (first frames)))
        (is (= 8 (sixel:frame-width f)))
        (is (= 4 (sixel:frame-height f)))
        (is (eq :rgb888 (sixel:frame-pixelformat f)))
        (is (equalp (checkerboard 8 4) (sixel:frame-pixels f)))))))

(test load-image-with-callback
  (with-temp-path (png "png")
    (sixel:write-image png (checkerboard 4 4) 4 4)
    (let ((seen '()))
      (is (null (sixel:load-image png :function (lambda (f) (push f seen)))))
      (is (= 1 (length seen))))))

(test load-image-callback-error-is-resignalled
  (with-temp-path (png "png")
    (sixel:write-image png (checkerboard 4 4) 4 4)
    (signals division-by-zero
      (sixel:load-image png :function (lambda (f) (declare (ignore f))
                                        (/ 1 (length "")))))))

(test load-missing-file-signals
  (signals error (sixel:load-image "/nonexistent/nope.png")))

(test scale-image
  (let ((out (sixel:scale-image (checkerboard 4 4 :cell 4) 4 4 8 2
                                :resampling :nearest)))
    (is (= (* 8 2 3) (length out)))
    (is (equalp #(255 0 0) (subseq out 0 3)))))

(test scale-rgba-image
  (let* ((px (make-array (* 2 2 4) :element-type '(unsigned-byte 8)
                                   :initial-element 128))
         (out (sixel:scale-image px 2 2 4 4 :pixelformat :rgba8888
                                            :resampling :nearest)))
    (is (= 48 (length out)))))

(test normalize-pixels
  (let ((g8 (make-array 4 :element-type '(unsigned-byte 8)
                          :initial-contents '(0 85 170 255))))
    (multiple-value-bind (out fmt) (sixel:normalize-pixels g8 2 2 :g8)
      (is (member fmt '(:g8 :rgb888)))
      (is (plusp (length out))))))

;;; Encoder / decoder objects

(test encode-file-to-string
  (with-temp-path (png "png")
    (sixel:write-image png (checkerboard 16 12) 16 12)
    (let ((s (sixel:encode-file-to-string png :colors 4)))
      (is (dcs-p (string-right-trim '(#\Newline #\Return) s))))))

(test encoder-resizes
  (with-temp-path (png "png")
    (sixel:write-image png (checkerboard 16 12) 16 12)
    (let ((s (sixel:encode-file-to-string png :width 32 :height 24
                                              :diffusion :none)))
      (multiple-value-bind (pixels w h) (sixel:decode s)
        (declare (ignore pixels))
        (is (= 32 w))
        (is (= 24 h))))))

(test encoder-rejects-bad-option-value
  (sixel:with-encoder (e)
    (signals sixel:sixel-error (sixel:encoder-set-option e :diffusion :bogus))
    (signals error (sixel:encoder-set-option e :no-such-option 1))))

(test encoder-missing-file-signals
  (with-temp-path (out "six")
    (sixel:with-encoder (e :outfile out)
      (signals sixel:sixel-error
        (sixel:encode-file e "/nonexistent/nope.png")))))

(test decode-file-to-png
  (with-temp-path (six "six")
    (with-open-file (s six :direction :output :if-exists :supersede
                           :external-format :latin-1)
      (write-string (sixel:encode-to-string (checkerboard 6 6) 6 6) s))
    (with-temp-path (png "png")
      (sixel:decode-file six png)
      (let ((f (first (sixel:load-image png))))
        (is (= 6 (sixel:frame-width f)))
        (is (= 6 (sixel:frame-height f)))))))
