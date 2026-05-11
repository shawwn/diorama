(defsystem "diorama"
  :description "SBCL drives, browser draws: thin WebSocket bridge from CL to three.js."
  :version "0.1.0"
  :author "Shawn Presser <shawwncode@gmail.com>"
  :license "MIT"
  :depends-on ("bordeaux-threads"
               "hunchensocket")
  :pathname "src/"
  :serial t
  :components ((:file "package")
               (:file "json")
               (:file "scene")
               (:file "server")
               (:file "api")))
