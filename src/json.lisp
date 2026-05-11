(in-package #:diorama)

;;;; A small, self-contained JSON encoder.
;;;;
;;;; Mapping (Lisp -> JSON):
;;;;   nil               -> null
;;;;   t                 -> true
;;;;   :null/:true/:false -> the corresponding JSON literal
;;;;   integer / number  -> number
;;;;   keyword / symbol  -> string (downcased symbol-name)
;;;;   string            -> string
;;;;   hash-table        -> object
;;;;   plist             -> object   (every other element is a keyword/symbol/string)
;;;;   other list        -> array
;;;;   vector            -> array

(defun plistp (x)
  (and (consp x)
       (evenp (length x))
       (loop for (k) on x by #'cddr
             always (or (keywordp k) (symbolp k) (stringp k)))))

(defun json-key-string (k)
  (etypecase k
    (string k)
    (symbol (string-downcase (symbol-name k)))))

(defun write-json-string (s stream)
  (write-char #\" stream)
  (loop for ch across s do
    (case ch
      (#\\ (write-string "\\\\" stream))
      (#\" (write-string "\\\"" stream))
      (#\Newline (write-string "\\n" stream))
      (#\Return  (write-string "\\r" stream))
      (#\Tab     (write-string "\\t" stream))
      (#\Backspace (write-string "\\b" stream))
      (#\Page    (write-string "\\f" stream))
      (t (if (char< ch #\Space)
             (format stream "\\u~4,'0x" (char-code ch))
             (write-char ch stream)))))
  (write-char #\" stream))

(defun json-encode (x stream)
  (cond
    ((null x)        (write-string "null" stream))
    ((eq x t)        (write-string "true" stream))
    ((eq x :null)    (write-string "null" stream))
    ((eq x :true)    (write-string "true" stream))
    ((eq x :false)   (write-string "false" stream))
    ((integerp x)    (princ x stream))
    ((numberp x)     (format stream "~f" x))
    ((stringp x)     (write-json-string x stream))
    ((keywordp x)    (write-json-string (string-downcase (symbol-name x)) stream))
    ((symbolp x)     (write-json-string (string-downcase (symbol-name x)) stream))
    ((hash-table-p x) (json-encode-hash x stream))
    ((plistp x)      (json-encode-plist x stream))
    ((listp x)       (json-encode-array x stream))
    ((vectorp x)     (json-encode-array (coerce x 'list) stream))
    (t               (write-json-string (princ-to-string x) stream))))

(defun json-encode-plist (plist stream)
  (write-char #\{ stream)
  (loop for (k v) on plist by #'cddr
        for first = t then nil
        unless first do (write-char #\, stream)
        do (write-json-string (json-key-string k) stream)
           (write-char #\: stream)
           (json-encode v stream))
  (write-char #\} stream))

(defun json-encode-hash (ht stream)
  (write-char #\{ stream)
  (let ((first t))
    (maphash (lambda (k v)
               (unless first (write-char #\, stream))
               (setf first nil)
               (write-json-string (json-key-string k) stream)
               (write-char #\: stream)
               (json-encode v stream))
             ht))
  (write-char #\} stream))

(defun json-encode-array (list stream)
  (write-char #\[ stream)
  (loop for (item . rest) on list do
        (json-encode item stream)
        (when rest (write-char #\, stream)))
  (write-char #\] stream))

(defun to-json (x)
  "Encode X to a fresh JSON string."
  (with-output-to-string (s) (json-encode x s)))
