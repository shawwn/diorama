(in-package #:diorama)

(defvar *host* "127.0.0.1")
(defvar *port* 7654)
(defvar *web-root*
  (asdf:system-relative-pathname "diorama" "web/"))

(defvar *server* nil)

(defclass diorama-acceptor (hunchensocket:websocket-acceptor
                            hunchentoot:easy-acceptor)
  ())

(defclass scene-room (hunchensocket:websocket-resource)
  ()
  (:default-initargs :client-class 'scene-client))

(defclass scene-client (hunchensocket:websocket-client) ())

(defvar *room* (make-instance 'scene-room))

(defun ws-dispatcher (request)
  (when (string= (hunchentoot:script-name request) "/ws")
    *room*))

(pushnew 'ws-dispatcher hunchensocket:*websocket-dispatch-table* :test #'eq)

(defmethod hunchensocket:client-connected ((room scene-room) client)
  (declare (ignore room))
  (hunchensocket:send-text-message
   client
   (to-json (list :op "snapshot" :objects (snapshot)))))

(defmethod hunchensocket:client-disconnected ((room scene-room) client)
  (declare (ignore room client)))

(defmethod hunchensocket:text-message-received ((room scene-room) client message)
  (declare (ignore room client message)))

(defun broadcast (message-plist)
  (let ((payload (to-json message-plist)))
    (dolist (client (hunchensocket:clients *room*))
      (handler-case (hunchensocket:send-text-message client payload)
        (error () nil)))))

(defun start (&key (host *host*) (port *port*))
  "Start the diorama server. Visit http://<host>:<port>/ in a browser."
  (when *server* (stop))
  (setf hunchentoot:*dispatch-table*
        (list (hunchentoot:create-regex-dispatcher
               "^/$"
               (lambda ()
                 (hunchentoot:handle-static-file
                  (merge-pathnames "index.html" *web-root*))))
              (hunchentoot:create-folder-dispatcher-and-handler "/" *web-root*)))
  (setf *server*
        (make-instance 'diorama-acceptor
                       :address host
                       :port port))
  (hunchentoot:start *server*)
  (format t "~&diorama listening on http://~a:~a/~%" host port)
  *server*)

(defun stop ()
  (when *server*
    (hunchentoot:stop *server*)
    (setf *server* nil)))

(defun running-p () (not (null *server*)))
