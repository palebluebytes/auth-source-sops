;;; tests/test-helper.el --- Shared testing utilities -*- lexical-binding: t -*-

(require 'ert)
(require 'cl-lib)
(require 'json)

(defvar auth-source-sops-test-dir
  (file-name-directory (or load-file-name buffer-file-name)))

;; Load the library
(require 'auth-source-sops (expand-file-name "../auth-source-sops.el" auth-source-sops-test-dir))

;;; Fixture
;;
;; A plaintext credential set shared by the unit tests.  Instead of mocking the
;; YAML/JSON parser, tests serialise this with `json-encode' and let the real
;; `json-parse-string' (via `auth-source-sops-parse') run, so the actual parse
;; path is exercised.

(defconst auth-source-sops-test-fixture-data
  '((github . "1")
    (github.com . "2")
    (example@github.com . "3")
    (github.com:22 . "4")
    (example@github.com:22 . "5")
    (api.github.com . [((user . "apikey") (secret . "6"))])
    (origin@api.github.com . [((user . "override") (secret . "7"))])
    (nested . [((user . "example") (secret . "8") (test . ((deep . 1))))])
    (db.yaml:5432 . [((user . "postgres") (secret . "db-secret-yaml"))])
    (machine-yaml-alias . [((machine . "real-host.yaml") (user . "admin") (secret . "admin-secret-yaml"))])
    (multiple@yaml-host . [((port . 80) (secret . "p80-yaml"))
                           ((port . 443) (secret . "p443-yaml"))])
    (repro-machine . [((machine . "machine.example.com") (password . "secure"))])
    (repro-sudo . [((host . "sudo-host") (port . "sudo") (user . "root") (password . "sudo-password"))])
    (me@email.com@complex-host:99 . "99")
    (me@email.com@complex-host:123 . "99"))
  "Plaintext credential fixture shared by the unit tests.")

(defun auth-source-sops-test-fixture-json ()
  "Return the whole fixture serialised as a JSON document string."
  (json-encode auth-source-sops-test-fixture-data))

(defun auth-source-sops-test--branch-json (key)
  "Return the fixture branch for KEY serialised as a JSON string."
  (json-encode
   (cdr (cl-find (format "%s" key) auth-source-sops-test-fixture-data
                 :key (lambda (pair) (format "%s" (car pair)))
                 :test #'string-equal))))

(defmacro auth-source-sops-test-with-temp-file (var-name suffix &rest body)
  "Create a temp file, assign path to VAR-NAME, run BODY, and delete file."
  (declare (indent 2))
  `(let ((,var-name (make-temp-file "auth-sops-test" nil ,suffix)))
     (unwind-protect
         (progn ,@body)
       (when (file-exists-p ,var-name)
         (delete-file ,var-name)))))

;;; Backend environments

(defmacro auth-source-sops-test-with-mock-environment (&rest body)
  "Run BODY with the backend served from the fixture via the :full method.
Only `auth-source-sops-decrypt' is stubbed; the real JSON parser runs.
Tests that need finer control (incremental, create, delete) install their
own stubs on top."
  (declare (indent 0))
  `(let ((temp-file (make-temp-file "auth-sops-unit-test" nil ".json")))
     (cl-letf (((symbol-function 'auth-source-sops-decrypt)
                (lambda () (auth-source-sops-test-fixture-json))))
       (unwind-protect
           (let ((auth-source-sops-file temp-file)
                 (auth-source-sops-age-key-source 'environment)
                 (auth-source-sops-search-method :full)
                 (auth-sources '(sops))
                 (auth-source-do-cache nil)
                 (auth-source-sops--raw-cache nil)
                 (auth-source-sops--derived-age-key nil)
                 (process-environment (copy-sequence process-environment)))
             (auth-source-sops-enable)
             ,@body)
         (when (file-exists-p temp-file) (delete-file temp-file))))))

(defun auth-source-sops-test--run-with-method (method thunk)
  "Call THUNK with the backend served from the fixture using search METHOD.
Both code paths are wired from the fixture with real JSON parsing: :full
decrypts the whole document, :incremental reads the raw document and each
extracted branch from the fixture, so no sops process runs either way."
  (let ((temp-file (make-temp-file "auth-sops-unit-test" nil ".json")))
    (cl-letf (((symbol-function 'auth-source-sops-decrypt)
               (lambda () (auth-source-sops-test-fixture-json)))
              ((symbol-function 'auth-source-sops-get-string-from-file)
               (lambda (&rest _) (auth-source-sops-test-fixture-json)))
              ((symbol-function 'auth-source-sops--extract-branch)
               (lambda (key) (auth-source-sops-test--branch-json key))))
      (unwind-protect
          (let ((auth-source-sops-file temp-file)
                (auth-source-sops-age-key-source 'environment)
                (auth-source-sops-search-method method)
                (auth-sources '(sops))
                (auth-source-do-cache nil)
                (auth-source-sops--raw-cache nil)
                (auth-source-sops--derived-age-key nil)
                (process-environment (copy-sequence process-environment)))
            (auth-source-sops-enable)
            (funcall thunk))
        (when (file-exists-p temp-file) (delete-file temp-file))))))

(defmacro auth-source-sops-test-with-method (method &rest body)
  "Run BODY against the fixture using search METHOD (`:full' or `:incremental')."
  (declare (indent 1))
  `(auth-source-sops-test--run-with-method ,method (lambda () ,@body)))

(defmacro auth-source-sops-test-search-both (&rest body)
  "Run BODY once per search method, so :full and :incremental stay in parity."
  (declare (indent 0))
  `(dolist (method '(:full :incremental))
     (auth-source-sops-test--run-with-method method (lambda () ,@body))))

(defun auth-source-sops-test-get-age-key ()
  "Get the test age key from the environment or file."
  (let ((key-file (expand-file-name "age" auth-source-sops-test-dir)))
    (with-temp-buffer
      (insert-file-contents key-file)
      (string-trim (buffer-string)))))

(defun auth-source-sops-test-get-age-recipient ()
  "Get the standard test age recipient."
  "age1yqvertkprae737vpmdgd82nnqkg2uh6xdlp9pv4eqchqa92yjpuskfevcv")

(provide 'test-helper)
