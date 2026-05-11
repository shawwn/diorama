;;;; A cube and a sphere on a dark plane; the cube spins.
;;;;
;;;; Usage from a REPL where diorama is already quickloaded:
;;;;
;;;;   (load "/path/to/diorama/examples/spin.lisp")
;;;;   (diorama-spin:run)     ; (re)build the scene and start spinning
;;;;   (diorama-spin:stop)    ; stop the spin thread; the scene stays

(defpackage #:diorama-spin
  (:use #:cl)
  (:export #:run #:stop))

(in-package #:diorama-spin)

(defvar *thread* nil)
(defvar *stop*   nil)

(defun build-scene ()
  (diorama:clear)
  (diorama:add "ground"
               :geometry :plane
               :material :standard
               :color "#1a1a1a"
               :position '(0 -1 0)
               :rotation (list (- (/ pi 2)) 0 0)
               :scale 20)
  (diorama:add "cube"
               :geometry :box
               :material :standard
               :color "#ff8800"
               :position '(-1 0 0))
  (diorama:add "ball"
               :geometry :sphere
               :material :standard
               :color "#22aaff"
               :position '(1.2 0 0)
               :scale 0.9))

(defun stop ()
  "Stop the spin loop. The scene objects remain."
  (setf *stop* t)
  (when *thread*
    (ignore-errors (bordeaux-threads:join-thread *thread*))
    (setf *thread* nil))
  (setf *stop* nil))

(defun run ()
  "Make sure the server is up, build the scene, and animate the cube."
  (unless (diorama:running-p) (diorama:start))
  (stop)
  (build-scene)
  (setf *thread*
        (bordeaux-threads:make-thread
         (lambda ()
           (loop with t0 = (get-internal-real-time)
                 until *stop*
                 for t1 = (get-internal-real-time)
                 for s  = (/ (- t1 t0)
                             (float internal-time-units-per-second 1d0))
                 do (diorama:update "cube"
                                    :rotation (list 0d0
                                                    (* s 1.5d0)
                                                    (* s 0.6d0)))
                    (sleep 1/60)))
         :name "diorama-spin")))
