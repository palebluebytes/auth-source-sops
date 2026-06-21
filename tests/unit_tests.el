;;; unit_tests.el --- Unit tests for auth-source-sops -*- lexical-binding: t -*-
(require 'cl-lib)
(require 'ert)
(require 'test-helper)

(ert-deftest auth-source-sops-parse-fixture-test ()
  "Real JSON parsing of the fixture yields the expected top-level entries."
  (let ((parsed (auth-source-sops-parse "file.json" (auth-source-sops-test-fixture-json))))
    (should (equal (cdr (assoc 'github.com parsed)) "2"))
    (should (equal (cdr (assoc 'github parsed)) "1"))))

(ert-deftest auth-source-sops-search-basic-test ()
  "Exact host search returns only that host's entries, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "github.com" :max 10)))
      ;; github.com, example@github.com, github.com:22, example@github.com:22
      ;; all parse to host "github.com"; api.github.com does NOT match.
      (should (= (length results) 4))
      (should (equal (plist-get (car results) :host) "github.com"))
      (should (equal (funcall (plist-get (car results) :secret)) "2")))))

(ert-deftest auth-source-sops-exact-host-match-test ()
  "A host search must not match stored hosts that merely contain it."
  (auth-source-sops-test-search-both
    (let ((hosts (mapcar (lambda (r) (plist-get r :host))
                         (auth-source-search :host "github.com" :max 10))))
      (should (member "github.com" hosts))
      (should-not (member "api.github.com" hosts)))))

(ert-deftest auth-source-sops-search-user-test ()
  "Test searching by user, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "api.github.com" :user "apikey")))
      (should (= (length results) 1))
      (should (equal (plist-get (car results) :user) "apikey")))))

(ert-deftest auth-source-sops-search-port-test ()
  "Test searching by port, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "github.com" :port 22)))
      (should (= (length results) 1))
      (should (equal (plist-get (car results) :port) 22)))))

(ert-deftest auth-source-sops-search-port-and-user-test ()
  "Test searching by port and user, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "github.com" :port 22 :user "example")))
      (should (= (length results) 1))
      (should (equal (plist-get (car results) :user) "example")))))

(ert-deftest auth-source-sops-list-precedence-test ()
  "Test that the first matching entry in a list is returned, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "yaml-host" :user "multiple" :port 443)))
      (should (= (length results) 1))
      (should (equal (funcall (plist-get (car results) :secret)) "p443-yaml")))))

(ert-deftest auth-source-sops-nested-list-test ()
  "Test searching inside nested structures, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "nested" :user "example")))
      (should (= (length results) 1))
      (should (equal (funcall (plist-get (car results) :secret)) "8")))))

(ert-deftest auth-source-sops-search-max-results-test ()
  "Test the :max parameter, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "yaml-host" :user "multiple" :max 2)))
      (should (= (length results) 2)))))

(ert-deftest auth-source-sops-repro-machine-alias-test ()
  "Test machine alias handling, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "repro-machine")))
      (should (= (length results) 1))
      (should (equal (plist-get (car results) :host) "machine.example.com")))))

(ert-deftest auth-source-sops-repro-sudo-string-port-test ()
  "Test sudo port handling, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host "repro-sudo")))
      (should (= (length results) 1))
      (should (equal (plist-get (car results) :port) "sudo")))))

;; Incremental Search Tests (Merged from incremental_test.el)

(ert-deftest auth-source-sops-incremental-extraction-test ()
  "Verify that incremental parsing uses sops --extract."
  (auth-source-sops-test-with-mock-environment
    (let ((extract-calls 0)
          (raw-content "\nkey1: ENC[...]\nkey2: ENC[...]\n"))
      ;; One seam: stub `--run-sops' instead of make-process and the
      ;; whole subprocess polling protocol (see ADR/architecture review).
      (cl-letf* (((symbol-function 'auth-source-sops-get-string-from-file)
                  (lambda (_path) raw-content))
                 ((symbol-function 'auth-source-sops-decrypt)
                  (lambda () (error "This should NOT be called in incremental mode")))
                 ((symbol-function 'auth-source-sops-parse)
                  (lambda (_file output)
                    (cond
                     ((string-match-p "ENC" output)
                      '(("github" . "enc")
                        ("api.github.com" . "enc")
                        ("origin@api.github.com" . "enc")))
                     ((string-match-p "api" output)
                      '((user . "apikey") (secret . "6")))
                     (t
                      '((secret . "secret-value"))))))
                 ((symbol-function 'auth-source-sops--run-sops)
                  (lambda (args)
                    (if (member "--extract" args)
                        (let ((key (nth 2 args)))
                          (setq extract-calls (1+ extract-calls))
                          (if (string-match "api" key)
                              "user: apikey\nsecret: 6"
                            "example-secret"))
                      (error "Unexpected sops call: %S" args)))))
        (setq auth-source-sops-search-method :incremental)
        
        (let ((results (auth-source-search :host "github" :max 1)))
          (should (= (length results) 1))
          (should (equal (plist-get (car results) :host) "github"))
          (should (= extract-calls 1)))
        
        (let ((results (auth-source-search :host "api.github.com" :max 2)))
          (should (= (length results) 2))
          (should (equal (plist-get (car results) :host) "api.github.com"))
          (should (= extract-calls 3)))))))

;; Creation Tests (Merged from create_test.el)

(ert-deftest auth-source-sops-create-new-test ()
  "Verify that creating a new entry works."
  (auth-source-sops-test-with-mock-environment
    (let ((set-calls 0)
          (last-payload nil))
      (cl-letf* (((symbol-function 'auth-source-sops--get-raw-structure) (lambda () nil))
                 ((symbol-function 'read-string) (lambda (_prompt &optional _init _hist default) (or default "testuser")))
                 ((symbol-function 'read-passwd) (lambda (_prompt) "testpass"))
                 ((symbol-function 'auth-source-sops-get-string-from-file) (lambda (_) "fake-key"))
                 ((symbol-function 'auth-source-sops--run-sops)
                  (lambda (args)
                    (when (member "set" args)
                      (setq set-calls (1+ set-calls))
                      (setq last-payload (nth 3 args)))
                    "")))
        
        (setq auth-source-sops-search-method :incremental)
        (let ((results (auth-source-search :host "newhost" :create t)))
          (should (= (length results) 1))
          (should (equal (plist-get (car results) :host) "newhost"))
          (should (equal (funcall (plist-get (car results) :secret)) "testpass"))
          (should (= set-calls 1))
          (should (string-match-p "testuser" last-payload))
          (should (string-match-p "testpass" last-payload)))))))

(ert-deftest auth-source-sops-cleanup-test ()
  "Verify cache cleanup."
  (auth-source-sops-test-with-mock-environment
    (setq auth-source-sops--raw-cache '((host1 . "val1")))
    (auth-source-forget+ :host t)
    (should (null auth-source-sops--raw-cache))))

(ert-deftest auth-source-sops-permissions-test ()
  "Verify permission check logic."
  (auth-source-sops-test-with-mock-environment
    (cl-letf (((symbol-function 'auth-source-sops--file-modes) (lambda (_) #o600)))
      (should-not (auth-source-sops--check-permissions "/tmp/fake")))))

(ert-deftest auth-source-sops-wildcard-host-test ()
  "Verify wildcard host search support, under both methods."
  (auth-source-sops-test-search-both
    (let ((results (auth-source-search :host t :max 10)))
      (should (= (length results) 10)))))

;;; Dispatcher: unknown search method (the stricter pcase error)

(ert-deftest auth-source-sops-unknown-search-method-test ()
  "An unrecognised search method signals an error instead of defaulting."
  (auth-source-sops-test-with-mock-environment
    (let ((auth-source-sops-search-method :bogus))
      (should-error (auth-source-sops--multiple-results "github.com" nil nil)
                    :type 'error))))

;;; Search failure isolation (auth-source-sops-error-on-fail)

(ert-deftest auth-source-sops-search-error-fallback-test ()
  "A sops failure returns nil when `error-on-fail' is nil, else signals."
  (auth-source-sops-test-with-mock-environment
    (cl-letf (((symbol-function 'auth-source-sops-decrypt)
               (lambda () (error "Sops decrypt failed: boom"))))
      (let ((auth-source-sops-error-on-fail nil))
        (should (null (auth-source-sops--multiple-results "github.com" nil nil))))
      (let ((auth-source-sops-error-on-fail t))
        (should-error (auth-source-sops--multiple-results "github.com" nil nil))))))

;;; --run-sops: failure and timeout (testing the invocation module itself,
;;; the one place where stubbing make-process is the right layer)

(ert-deftest auth-source-sops-run-sops-failure-test ()
  "A non-zero sops exit signals an error naming the subcommand and stderr."
  (cl-letf (((symbol-function 'auth-source-sops--ensure-age-key) (lambda () nil))
            ((symbol-function 'set-process-query-on-exit-flag) (lambda (&rest _) nil))
            ((symbol-function 'get-buffer-process) (lambda (_) nil))
            ((symbol-function 'process-live-p) (lambda (_) nil))
            ((symbol-function 'process-exit-status) (lambda (_) 1))
            ((symbol-function 'accept-process-output) (lambda (&rest _) t))
            ((symbol-function 'make-process)
             (lambda (&rest args)
               (with-current-buffer (plist-get args :stderr) (insert "boom"))
               (funcall (plist-get args :sentinel) 'fake "exited\n")
               'fake)))
    (let ((err (should-error (auth-source-sops--run-sops (list "decrypt" "f"))
                             :type 'error)))
      (should (string-match-p "decrypt" (cadr err)))
      (should (string-match-p "boom" (cadr err))))))

(ert-deftest auth-source-sops-run-sops-timeout-test ()
  "A sops process that never exits is killed and signals a timeout."
  (let ((clock -1))
    (cl-letf (((symbol-function 'auth-source-sops--ensure-age-key) (lambda () nil))
              ((symbol-function 'set-process-query-on-exit-flag) (lambda (&rest _) nil))
              ((symbol-function 'get-buffer-process) (lambda (_) nil))
              ((symbol-function 'process-live-p) (lambda (_) t)) ; never finishes
              ((symbol-function 'accept-process-output) (lambda (&rest _) t))
              ((symbol-function 'delete-process) (lambda (_) nil))
              ((symbol-function 'make-process) (lambda (&rest _) 'fake))
              ((symbol-function 'float-time)
               (lambda (&rest _) (setq clock (1+ clock)) (if (zerop clock) 0.0 1.0e6))))
      (let ((err (should-error (auth-source-sops--run-sops (list "decrypt" "f"))
                               :type 'error)))
        (should (string-match-p "timed out" (cadr err)))))))

;;; --save-entry: the indexed-array path (ADR-0003) and delete paths

(ert-deftest auth-source-sops-save-entry-array-test ()
  "Saving multiple credential sets writes one indexed sops set per element."
  (auth-source-sops-test-with-mock-environment
    (let ((set-paths nil))
      (cl-letf (((symbol-function 'auth-source-sops--get-raw-structure) (lambda () nil))
                ((symbol-function 'auth-source-sops--run-sops)
                 (lambda (args)
                   (when (member "set" args) (push (nth 2 args) set-paths))
                   "")))
        (auth-source-sops--save-entry
         "arrayhost"
         [((user . "u1") (secret . "s1")) ((user . "u2") (secret . "s2"))])
        (should (equal (nreverse set-paths)
                       '("[\"arrayhost\"][0]" "[\"arrayhost\"][1]")))))))

(ert-deftest auth-source-sops-delete-single-entry-test ()
  "Deleting the only credential set under a key unsets that key."
  (auth-source-sops-test-with-mock-environment
    (let ((unset-keys nil))
      (cl-letf (((symbol-function 'auth-source-sops--extract-branch) (lambda (_k) "x"))
                ((symbol-function 'auth-source-sops-parse)
                 (lambda (_f _o) '((user . "u") (secret . "s"))))
                ((symbol-function 'auth-source-sops--run-sops)
                 (lambda (args)
                   (when (member "unset" args) (push (nth 2 args) unset-keys))
                   "")))
        (auth-source-sops--do-delete
         (list (list :sops-key "delhost" :sops-index 0)) nil nil nil nil)
        (should (equal unset-keys '("[\"delhost\"]")))))))

(ert-deftest auth-source-sops-delete-array-element-test ()
  "Deleting one of several credential sets rewrites the array without it."
  (auth-source-sops-test-with-mock-environment
    (let ((set-paths nil))
      (cl-letf (((symbol-function 'auth-source-sops--get-raw-structure) (lambda () nil))
                ((symbol-function 'auth-source-sops--extract-branch) (lambda (_k) "x"))
                ((symbol-function 'auth-source-sops-parse)
                 (lambda (_f _o) [((user . "u0") (secret . "s0"))
                                  ((user . "u1") (secret . "s1"))]))
                ((symbol-function 'auth-source-sops--run-sops)
                 (lambda (args)
                   (when (member "set" args) (push (nth 2 args) set-paths))
                   "")))
        ;; Delete index 0; index 1 should be rewritten as the lone element.
        (auth-source-sops--do-delete
         (list (list :sops-key "multi" :sops-index 0)) nil nil nil nil)
        (should (equal (nreverse set-paths) '("[\"multi\"][0]")))))))

(provide 'unit-tests)
