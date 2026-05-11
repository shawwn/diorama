(defpackage #:diorama
  (:use #:cl)
  (:local-nicknames (#:bt #:bordeaux-threads))
  (:export #:start
           #:stop
           #:running-p
           #:add
           #:update
           #:remove-object
           #:clear
           #:snapshot
           #:*host*
           #:*port*
           #:*web-root*))
