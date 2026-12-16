;;; probe.el --- Org-owned presentation with Scheme classification -*- lexical-binding: t; -*-

(defvar probe-host-kind nil)
(defconst probe-classification-faces
  '(font-lock-string-face font-lock-comment-face font-lock-comment-delimiter-face
    font-lock-doc-face font-lock-doc-markup-face font-lock-keyword-face
    font-lock-function-name-face font-lock-variable-name-face font-lock-type-face
    font-lock-constant-face font-lock-builtin-face font-lock-warning-face
    font-lock-preprocessor-face font-lock-negation-char-face
    font-lock-regexp-grouping-backslash font-lock-regexp-grouping-construct))

(defun probe-face-classes (position)
  ;; Use only known symbolic classes. Do not propagate anonymous face specs,
  ;; mode-owned display, or any of the language buffer's bookkeeping.
  (let (faces)
    (dolist (property '(face font-lock-face))
      (dolist (candidate (ensure-list (get-text-property position property)))
        (when (memq candidate probe-classification-faces)
          (cl-pushnew candidate faces))))
    (nreverse faces)))

(defun probe-classification-runs (source mode syntax-p)
  (unless probe-scheme-buffer
    (setq probe-scheme-buffer (generate-new-buffer " *STM classification view*")))
  (with-current-buffer probe-scheme-buffer
    (erase-buffer)
    (insert source " ")
    (unless (eq major-mode mode) (probe-initialize-scheme mode))
    (font-lock-ensure)
    (let ((position (point-min))
          (end (+ (point-min) (length source)))
          (default-syntax (and syntax-p (syntax-table)))
          runs)
      (while (< position end)
        (let* ((faces (probe-face-classes position))
               (syntax (and syntax-p (or (get-text-property position 'syntax-table) default-syntax)))
               (next (next-property-change position nil end)))
          (when (or faces syntax)
            (push (list (1- position) (1- next) faces syntax) runs))
          (setq position next)))
      (nreverse runs))))

(defun probe-host-present (begin end)
  (unless (eq probe-host-kind 'uniform)
    (when-let* ((mode (org-src-get-lang-mode-if-bound "scheme")))
      (let ((runs (condition-case nil
                      (probe-classification-runs
                       (buffer-substring-no-properties begin end) mode
                       (eq probe-host-kind 'classified-syntax))
                    (error nil))))
        (pcase-dolist (`(,from ,to ,faces ,syntax) runs)
          (when faces
            (put-text-property (+ begin from) (+ begin to) 'face
                               (if (cdr faces) faces (car faces))))
          (when syntax
            (put-text-property (+ begin from) (+ begin to) 'syntax-table syntax))))))
  (font-lock-append-text-property begin end 'face 'org-block))

(defun probe-with-host (kind run)
  (let ((probe-host-kind kind))
    (probe-with-matcher
     'both
     (lambda ()
       (advice-add 'probe-keyword-pass :around #'probe-direct-request)
       (unwind-protect
           (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme) #'probe-host-present))
             (funcall run))
         (advice-remove 'probe-keyword-pass #'probe-direct-request))))))

(defun probe-host-presentation (syntax-p)
  (let (result)
    (dotimes (offset (buffer-size))
      (let ((position (1+ offset)))
        (push (cons (get-text-property position 'face)
                    (and syntax-p (get-text-property position 'syntax-table))) result)))
    result))

(defun probe-host-snapshot (variant syntax-p)
  (probe-with-fixture
   5 variant
   (lambda ()
     (font-lock-ensure)
     (let ((initial (probe-host-presentation syntax-p)))
       (dolist (entry probe-cases) (probe-edit (probe-position (cadr entry) 5)))
       (list initial (probe-host-presentation syntax-p))))))

(defun probe-host-test-keyword (limit)
  (when (re-search-forward "AUDIT-HOST" limit t)
    (add-text-properties (match-beginning 0) (match-end 0)
                         '(font-lock-face font-lock-warning-face display "foreign-display"
                           invisible probe-host-hidden probe-host-custom foreign))
    t))

(define-derived-mode probe-host-audit-mode scheme-mode "Host audit Scheme"
  (setq-local font-lock-extra-managed-props
              (append '(display invisible probe-host-custom) font-lock-extra-managed-props))
  (font-lock-add-keywords nil '((probe-host-test-keyword)) 'append))

(defconst probe-host-test-source
  "* Host\nOutside HOLDER and [[https://example.org][LINK]].\n** Fold\nHere $(math \"AUDIT-HOST\")$ remains.\n\n#+begin_texmacs\n(concat\n  \t\"BLOCK\")\n#+end_texmacs\n")

(defun probe-host-lifecycle (variant)
  (cl-letf (((symbol-function 'probe-fixture) (lambda (_) probe-host-test-source)))
    (probe-with-fixture
     1 variant
     (lambda ()
       (setq-local major-mode-remap-alist '((scheme-mode . probe-host-audit-mode)))
       (org-fold-show-all)
       (let ((mark (probe-position-of "AUDIT-HOST"))
             (holder (probe-position-of "HOLDER"))
             (tab (probe-position-of "\t")))
         (with-silent-modifications
           (put-text-property holder (1+ holder) 'display "org-owner"))
         (goto-char (probe-position-of "** Fold"))
         (org-fold-hide-subtree)
         (font-lock-ensure)
         (cl-assert (org-fold-folded-p mark))
         (org-fold-show-subtree)
         (cl-assert (not (invisible-p mark)))
         (cl-assert (equal "org-owner" (get-text-property holder 'display)))
         (cl-assert (null (get-text-property tab 'display)))
         (dolist (property '(invisible org-src-invisible font-lock-face display probe-host-custom))
           (cl-assert (null (get-text-property mark property))))
         (princ (format "host-lifecycle/%s face=%S syntax=%S tab-display=%S outside-display=%S\n"
                        variant (get-text-property mark 'face)
                        (not (null (get-text-property mark 'syntax-table)))
                        (get-text-property tab 'display) (get-text-property holder 'display)))
         (if (eq variant 'uniform)
             (cl-assert (equal (ensure-list (get-text-property mark 'face)) '(org-block)))
           (cl-assert (memq 'font-lock-warning-face (ensure-list (get-text-property mark 'face)))))
         (cl-assert (eq (eq variant 'classified-syntax)
                        (not (null (get-text-property mark 'syntax-table)))))
         (let ((begin (probe-position-of "$(math \"AUDIT-HOST\")$")))
           (let ((end (car (org-texmacs--fragment-object-scan begin (point-max)))))
             (font-lock-unfontify-region begin end)
             (cl-assert (null (get-text-property mark 'face)))
             (cl-assert (null (get-text-property mark 'syntax-table)))
             (font-lock-flush begin end)
             (font-lock-ensure)
             (cl-assert (get-text-property mark 'org-texmacs--font-lock-owner))
             (cl-assert (memq 'org-block (ensure-list (get-text-property mark 'face))))))
         (goto-char (+ mark (length "AUDIT-HOST\")")))
         (let ((closing (point)))
           (cl-assert (eq (char-after closing) ?$))
           (delete-char 1)
           (font-lock-ensure)
           (cl-assert (not (memq 'font-lock-warning-face (ensure-list (get-text-property mark 'face)))))
           (cl-assert (not (memq 'org-block (ensure-list (get-text-property mark 'face)))))
           (cl-assert (not (get-text-property mark 'syntax-table)))
           (goto-char closing)
           (insert "$")
           (font-lock-ensure)
           (cl-assert (get-text-property mark 'org-texmacs--font-lock-owner)))
         (setq-local org-texmacs--font-lock-enabled nil)
         (font-lock-ensure)
         (cl-assert (not (memq 'org-block (ensure-list (get-text-property mark 'face)))))
         (cl-assert (not (get-text-property mark 'syntax-table)))
         (cl-assert (equal "org-owner" (get-text-property holder 'display))))))))

(defun probe-host-benchmark (backend)
  (probe-local 10 backend probe-cases)
  (let ((rows (probe-backend-counts backend)))
    (princ (format "refresh/%s=%S\n" backend rows))
    rows))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region) (getenv "PROBE_SOURCE")))
(advice-add 'org-texmacs--worker-request :before #'probe-no-worker)
(load (getenv "PROBE_EDITING_TESTS") nil t)
(princ "40 timed edits after 5 warmups; median/p95; counts traced separately\n")

(dolist (variant '(uniform classified classified-syntax))
  (probe-with-host variant
    (lambda () (probe-run-check (list variant 'host-lifecycle) (lambda () (probe-host-lifecycle variant))))))

(let ((direct-face (probe-with-backend 'direct (lambda () (probe-host-snapshot 'direct nil))))
      (direct-full (probe-with-backend 'direct (lambda () (probe-host-snapshot 'direct t)))))
  (probe-with-host 'classified
    (lambda ()
      (probe-run-check 'classified-face-parity
        (lambda () (cl-assert (equal direct-face (probe-host-snapshot 'classified nil)))))))
  (probe-with-host 'classified-syntax
    (lambda ()
      (probe-run-check 'classified-face-and-syntax-parity
        (lambda () (cl-assert (equal direct-full (probe-host-snapshot 'classified-syntax t))))))))

(let ((direct (probe-with-backend 'direct (lambda () (probe-host-benchmark 'direct)))))
  (dolist (variant '(uniform classified classified-syntax))
    (let ((rows (probe-with-host variant (lambda () (probe-host-benchmark variant)))))
      (probe-run-check (list variant 'complex-refresh-parity)
        (lambda ()
          (cl-assert (equal (mapcar (lambda (r) (cl-subseq r 0 3)) direct)
                            (mapcar (lambda (r) (cl-subseq r 0 3)) rows)))
          (dolist (row rows)
            (cl-assert (= 28 (nth 2 row)))
            (cl-assert (= (if (eq variant 'uniform) 0 1) (nth 3 row)))))))))

(probe-with-host 'classified-syntax
  (lambda ()
    (probe-run-check 'inline-lifecycle #'probe-inline-lifecycle)
    (probe-run-check 'native-and-expansion #'probe-native-expansion)
    (let* ((selector '(and "^org-texmacs-\\(font-lock-\\|edit-mode-org-src-dispatch$\\)"
                           (not "^org-texmacs-font-lock-\\(existing-buffer-fresh-load\\|jit-region-extension\\|scheme-mode-failure\\)$")))
           (stats (ert-run-tests-batch selector)))
      (cl-incf probe-errors (ert-stats-completed-unexpected stats))
      (princ (format "retained-in-process-ert unexpected=%d\n" (ert-stats-completed-unexpected stats))))))
;; The comparison records incompatibilities instead of discarding their reports.
(princ (format "experimental-failures=%d\n" probe-errors))
