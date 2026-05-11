(in-package #:diorama)

(defvar *scene-lock* (bt:make-recursive-lock "diorama-scene"))
(defvar *scene* (make-hash-table :test 'equal)
  "id (string) -> plist of object properties.")

(defun normalize-id (id)
  (etypecase id
    (string id)
    (symbol (string-downcase (symbol-name id)))
    (integer (princ-to-string id))))

(defun merge-props (existing new)
  "Overlay NEW onto EXISTING (last write wins), returning a fresh plist."
  (let ((out (copy-list existing)))
    (loop for (k v) on new by #'cddr
          do (setf (getf out k) v))
    out))

(defun snapshot ()
  "List of `(:id <id> ...rest of props...)` plists for every scene object."
  (bt:with-recursive-lock-held (*scene-lock*)
    (loop for id being the hash-keys of *scene*
            using (hash-value props)
          collect (list* :id id props))))
