(in-package #:diorama)

;;;; Scene API.
;;;;
;;;; Recognized object props (all optional):
;;;;   :geometry   :box | :sphere | :plane | :cylinder | :cone | :torus
;;;;   :material   :standard | :basic | :phong | :normal
;;;;   :color      "#rrggbb" or any CSS color
;;;;   :position   (x y z)
;;;;   :rotation   (rx ry rz)  in radians, XYZ Euler order
;;;;   :scale      number or (sx sy sz)
;;;;   :visible    t / :false
;;;;
;;;; Unknown props are forwarded to the browser; extend the JS side to use them.

(defun add (id &rest props)
  "Add or replace the object named ID."
  (let ((id (normalize-id id)))
    (bt:with-recursive-lock-held (*scene-lock*)
      (setf (gethash id *scene*) (copy-list props)))
    (broadcast (list* :op "add" :id id props))
    id))

(defun update (id &rest props)
  "Merge PROPS into the existing object named ID. Creates it if absent."
  (let ((id (normalize-id id)))
    (bt:with-recursive-lock-held (*scene-lock*)
      (setf (gethash id *scene*)
            (merge-props (gethash id *scene*) props)))
    (broadcast (list* :op "update" :id id props))
    id))

(defun remove-object (id)
  (let ((id (normalize-id id)))
    (bt:with-recursive-lock-held (*scene-lock*)
      (remhash id *scene*))
    (broadcast (list :op "remove" :id id))
    id))

(defun clear ()
  (bt:with-recursive-lock-held (*scene-lock*)
    (clrhash *scene*))
  (broadcast '(:op "clear")))
