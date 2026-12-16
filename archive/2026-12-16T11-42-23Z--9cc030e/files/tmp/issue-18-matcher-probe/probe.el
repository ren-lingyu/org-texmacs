;;; probe.el --- Org Font Lock matcher experiment -*- lexical-binding: t; -*-

(defvar probe-matcher-mode nil)
(defvar probe-errors 0)
(defconst probe-inline-prefix (regexp-opt '("$(" "\\((")))
(defconst probe-with-native-prefix
  (concat probe-inline-prefix
          "\\|^[ \t]*#\\+begin_\\(?:texmacs\\|equation\\*?\\)\\(?:[ \t]\\|$\\)"))

(defun probe-paint-context (context begin limit)
  (let* ((kind (car context))
         (cb (nth 3 context))
         (ce (nth 4 context))
         (spans (if (eq kind 'block)
                    (and (eq probe-matcher-mode 'both) (list (cons cb ce)))
                  (org-texmacs--font-lock-paragraph-spans cb ce))))
    (dolist (span spans)
      (when (and (<= begin (car span)) (<= (cdr span) limit))
        (with-silent-modifications
          (org-unfontify-region (car span) (cdr span))
          (org-texmacs--font-lock-scheme (car span) (cdr span))
          (put-text-property (nth 1 context) (nth 2 context)
                             'org-texmacs--font-lock-owner (list t)))))))

(defun probe-context-at (position limit)
  (when (< position limit)
    (car (org-texmacs--font-lock-contexts position (1+ position)))))

(defun probe-keyword-pass (limit)
  "Apply Scheme presentation in one late Org Font Lock matcher pass."
  (when (and org-texmacs--font-lock-enabled org-src-fontify-natively)
    (let ((begin (point))
          (pattern (if (eq probe-matcher-mode 'both)
                       probe-with-native-prefix probe-inline-prefix))
          (case-fold-search t)
          probe-staging)
      (unwind-protect
          (save-match-data
            (cl-labels ((visit (context)
                          (when context
                            (save-excursion (probe-paint-context context begin limit))
                            (goto-char (min limit (max (point) (nth 2 context)))))))
              ;; Recover a containing body even when its opening is before point.
              (let ((first (probe-context-at begin limit)))
                (when (eq (car first) 'block) (visit first)))
              (while (re-search-forward pattern limit t)
                (visit (probe-context-at (match-beginning 0) limit)))))
        (when probe-staging (kill-buffer probe-staging)))))
  ;; All matches were presented in this pass, as with Org's side-effecting rules.
  nil)

(defun probe-install-matcher ()
  (setq-local font-lock-fontify-region-function org-texmacs--font-lock-original)
  (font-lock-add-keywords nil '((probe-keyword-pass)) 'append))

(defun probe-with-matcher (kind run)
  (let ((probe-matcher-mode kind)
        (org-mode-hook (append org-mode-hook '(probe-install-matcher))))
    (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme) #'probe-stage-once))
      (funcall run))))

(defun probe-assert-stock-dispatch ()
  (cl-assert (eq font-lock-fontify-region-function org-texmacs--font-lock-original))
  (cl-assert (not (eq font-lock-fontify-region-function #'org-texmacs--font-lock-region))))

(defun probe-inline-fixture ()
  (concat "Plain $(math \"FIRST\")$ and \\((math \"SECOND\")\\).\n\n"
          "- Nested [fn:: \\((math \"NOTE\")\\)].\n\n"
          "Visible ~$(math \"CODE\")$~.\n\n"
          "| ordinary | $(math \"CELL\")$ |\n\n"
          "$(math \"BROKEN\")\n\n"
          "$(math \"TWO\n LINES\")$\n\n"
          "Opaque $(math \"[[https://example.org][LINK]] *BOLD*\")$.\n"))

(defun probe-position-of (text)
  (save-excursion
    (goto-char (point-min))
    (search-forward text)
    (match-beginning 0)))

(defun probe-inline-lifecycle ()
  (org-texmacs-test--with-font-lock (probe-inline-fixture)
    (probe-assert-stock-dispatch)
    (dolist (word '("FIRST" "SECOND" "NOTE" "LINES" "LINK" "BOLD"))
      (should (org-texmacs-test--font-lock-string-p word)))
    (dolist (word '("CODE" "CELL" "BROKEN"))
      (should-not (org-texmacs-test--font-lock-string-p word)))
    (let ((position (probe-position-of "LINK")))
      (dolist (property '(keymap mouse-face invisible org-emphasis))
        (should-not (get-text-property position property))))
    (goto-char (+ (probe-position-of "FIRST") (length "FIRST\")")))
    (let ((closing (point)))
      (should (eq (char-after closing) ?$))
      (delete-char 1)
      (jit-lock-fontify-now (1- closing) closing)
      (should-not (org-texmacs-test--font-lock-string-p "FIRST"))
      (goto-char closing)
      (insert "$")
      (jit-lock-fontify-now closing (1+ closing))
      (should (org-texmacs-test--font-lock-string-p "FIRST")))))

(defun probe-native-expansion ()
  (org-texmacs-test--with-font-lock
      "Prose anchor.\n\n#+begin_equation*\n(math \"BLOCK_FIRST\")\n#+end_equation*\n\nInline $(math \"INLINE_TAIL\")$.\n\n#+begin_table\n#+begin_texmacs\n(math \"WRAPPED\")\n#+end_texmacs\n#+end_table\n\nOutside.\n"
    (probe-assert-stock-dispatch)
    (dolist (word '("BLOCK_FIRST" "INLINE_TAIL" "WRAPPED"))
      (should (org-texmacs-test--font-lock-string-p word)))
    (let ((position (probe-position-of "BLOCK_FIRST")))
      (probe-edit position)
      (should (org-texmacs-test--font-lock-string-p "ALOCK_FIRST")))
    (let ((target (probe-position-of "WRAPPED"))
          (start (probe-position-of "anchor")))
      (let ((font-lock-extend-region-functions
             (append font-lock-extend-region-functions
                     (list (lambda ()
                             (when (< font-lock-end target)
                               (setq font-lock-end target)
                               t))))))
        (probe-edit start))
      (dolist (word '("ALOCK_FIRST" "INLINE_TAIL" "WRAPPED"))
        (let ((position (probe-position-of word)))
          (should (get-text-property position 'fontified))
          (should (get-text-property position 'syntax-table))
          (should (org-texmacs-test--font-lock-string-p word)))))))

(defun probe-plain-or-sparse (sparse)
  (let ((prefix (apply #'concat (make-list 128 "Other ordinary paragraph.\n\n"))))
    (concat prefix "EDITA ordinary words."
            (if sparse " A $(math \"SPARSE\")$ label." "")
            "\n\n" prefix)))

(defun probe-small (variant)
  (dolist (sparse '(nil t))
    (let ((source (probe-plain-or-sparse sparse)))
      (cl-letf (((symbol-function 'probe-fixture) (lambda (_) source))
                ((symbol-function 'probe-position) (lambda (anchor _) (probe-position-of anchor))))
        (probe-local 1 variant (list (list (if sparse 'sparse 'plain) "EDITA")))))))

(defun probe-run-check (name run)
  (condition-case err
      (progn (funcall run) (princ (format "PASS %s\n" name)))
    (error
     (cl-incf probe-errors)
     (princ (format "FAIL %s %S\n" name err)))))

(defun probe-observe-refresh (variant)
  (probe-with-fixture
   10 variant
   (lambda ()
     (font-lock-ensure)
     (mapcar
      (lambda (entry)
        (let ((position (probe-position (cadr entry) 10))
              (original font-lock-fontify-region-function)
              (count 0)
              results)
          (let ((font-lock-fontify-region-function
                 (lambda (&rest args)
                   (let ((result (apply original args)))
                     (push result results)
                     result)))
                (counter (lambda (&rest _) (cl-incf count))))
            (advice-add 'org-src-font-lock-fontify-block :before counter)
            (unwind-protect (probe-edit position)
              (advice-remove 'org-src-font-lock-fontify-block counter)))
          (list (car entry) (nreverse results) count)))
      probe-cases))))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region)
                                (getenv "PROBE_SOURCE")))
(advice-add 'org-texmacs--worker-request :before #'probe-no-worker)
(load (getenv "PROBE_EDITING_TESTS") nil t)
(princ "40 timed edits after 5 warmups; median/p95; separate call-count pass\n")
(probe-with-matcher 'inline (lambda () (probe-run-check 'inline-lifecycle #'probe-inline-lifecycle)))
(probe-with-matcher 'both (lambda () (probe-run-check 'native-and-expansion #'probe-native-expansion)))
(let ((baseline (probe-with-prototype (lambda () (probe-semantic-snapshot 'reuse)) t)))
  (probe-with-matcher 'both
    (lambda () (probe-run-check 'complex-property-parity
                           (lambda () (cl-assert (equal baseline (probe-semantic-snapshot 'matcher))))))))
(probe-with-prototype
 (lambda () (probe-small 'wrapper) (probe-local 10 'wrapper probe-cases)) t)
(probe-with-matcher 'inline (lambda () (probe-small 'inline-matcher)))
(probe-with-matcher 'both (lambda () (probe-local 10 'full-matcher probe-cases)))
(let ((wrapper (probe-with-prototype (lambda () (probe-observe-refresh 'wrapper)) t))
      (matcher (probe-with-matcher 'both (lambda () (probe-observe-refresh 'full-matcher)))))
  (princ (format "actual-refresh/wrapper=%S\nactual-refresh/matcher=%S\n" wrapper matcher))
  (probe-run-check
   'complex-refresh-parity
   (lambda ()
     (cl-assert (equal wrapper matcher))
     (dolist (result matcher)
       (cl-assert (eq 'jit-lock-bounds (caar (nth 1 result))))
       (cl-assert (= (nth 2 result) 28))))))
(probe-with-matcher 'both
  (lambda ()
    (let* ((selector '(and "^org-texmacs-font-lock-"
                           (not "^org-texmacs-font-lock-\\(existing-buffer-fresh-load\\|jit-region-extension\\)$")))
           (stats (ert-run-tests-batch selector)))
      (cl-incf probe-errors (ert-stats-completed-unexpected stats))
      (princ (format "retained-in-process-ert unexpected=%d\n" (ert-stats-completed-unexpected stats))))))
(cl-assert (zerop probe-errors))
