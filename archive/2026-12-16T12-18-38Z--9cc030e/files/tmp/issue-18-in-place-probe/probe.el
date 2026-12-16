;;; probe.el --- Apply stock Scheme fontification to narrowed Org payloads -*- lexical-binding: t; -*-

(defvar probe-in-place-kind nil)
(defvar probe-scheme-configuration nil)
(defvar probe-base-syntax nil)
(defconst probe-scheme-variables
  '(font-lock-keywords font-lock-keywords-case-fold-search font-lock-syntax-table
    font-lock--syntax-table-affects-ppss font-lock-syntactic-face-function
    font-lock-fontify-syntactically-function font-lock-extra-managed-props
    lisp-doc-string-elt-property syntax-ppss-table syntax-propertize-function
    syntax-propertize-extend-region-functions parse-sexp-lookup-properties
    parse-sexp-ignore-comments comment-start comment-end comment-start-skip
    comment-end-skip comment-use-syntax))

(defun probe-load-scheme-configuration ()
  ;; Initialize mode configuration once, outside measurement. This buffer never
  ;; contains STM payload text and is deleted before any experimental refresh.
  (with-temp-buffer
    (delay-mode-hooks (scheme-mode))
    (font-lock-set-defaults)
    (setq probe-base-syntax (syntax-table)
          probe-scheme-configuration
          (mapcar #'symbol-value probe-scheme-variables))))

(defun probe-in-place-scheme (begin end)
  (let ((face (nth 1 (assoc-string "scheme" org-src-block-faces t))))
    (save-restriction
      (narrow-to-region begin end)
      (cl-progv probe-scheme-variables probe-scheme-configuration
        (let ((syntax-ppss-wide nil)
              (syntax-ppss-narrow nil)
              (syntax-ppss-narrow-start nil)
              (syntax-ppss--updated-cache nil)
              (syntax-propertize--done begin)
              (before-change-functions (copy-sequence before-change-functions))
              (after-change-functions (copy-sequence after-change-functions)))
          (with-syntax-table (or font-lock-syntax-table probe-base-syntax)
            (when (eq probe-in-place-kind 'full)
              (font-lock-fontify-syntactically-region begin end))
            (font-lock-fontify-keywords-region begin end)))))
    (alter-text-property begin end 'syntax-table
                         (lambda (old) (or old probe-base-syntax)))
    (when (or (facep face) (listp face))
      (font-lock-append-text-property begin end 'face face))
    (font-lock-append-text-property begin end 'face 'org-block)
    (add-text-properties begin end '(font-lock-fontified t fontified t font-lock-multiline t))))

(defun probe-with-in-place (kind run)
  (let ((probe-in-place-kind kind))
    (probe-with-matcher
     'both
     (lambda ()
       (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme) #'probe-in-place-scheme))
         (funcall run))))))

(defun probe-org-state ()
  (list major-mode (syntax-table) font-lock-fontify-region-function
        font-lock-keywords syntax-propertize-function
        syntax-propertize-extend-region-functions
        (copy-tree before-change-functions) (copy-tree after-change-functions)
        (copy-tree syntax-ppss-wide) (copy-tree syntax-ppss-narrow)
        syntax-ppss-narrow-start syntax-propertize--done
        font-lock-extra-managed-props (point-min) (point-max)
        (buffer-chars-modified-tick) (buffer-modified-p) buffer-undo-list))

(defun probe-syntax-state-guard (original begin end)
  (let ((before (probe-org-state)))
    (funcall original begin end)
    (cl-assert (equal before (probe-org-state)))))

(defvar probe-locality-changes nil)
(defconst probe-locality-variables
  '(comment-end-skip comment-start-skip syntax-ppss--updated-cache
    syntax-propertize--done parse-sexp-lookup-properties
    syntax-ppss-narrow syntax-ppss-wide font-lock-keywords))

(defun probe-check-locality (original begin end)
  (let ((previously-local (mapcar #'local-variable-p probe-locality-variables)))
    (funcall original begin end)
    (cl-mapc (lambda (variable before)
               (let ((after (local-variable-p variable)))
                 (unless (eq before after)
                   (cl-pushnew (list variable before after) probe-locality-changes :test #'equal))))
             probe-locality-variables previously-local)))

(defconst probe-syntax-fixture
  "* Org heading\nBefore [[https://example.org][link]] and *bold*.\n\n\
Inline $(math \"a \\\"quoted\\\" marker\")$ then \\((math \"tail\")\\).\n\n\
#+begin_texmacs\n(document\n (define (f a) \"SCHEME DOC\" a)\n ; Ordinary comment\n #;(skip \"omitted\")\n (math \"two\n lines\"))\n#+end_texmacs\n\n\
After [[https://example.org][tail link]] and *tail bold*.\n")

(defconst probe-tab-fixture
  "* Heading\nOutside *bold*.\n\n#+begin_texmacs\n(concat\n\t\"tab-indented\")\n#+end_texmacs\n\nTail.\n")

(defun probe-tab-and-fold-snapshot ()
  (cl-letf (((symbol-function 'probe-fixture) (lambda (_) probe-tab-fixture)))
    (probe-with-fixture
     1 'enabled
     (lambda ()
       (goto-char (point-min))
       (org-fold-hide-subtree)
       (let ((tab (probe-position-of "\t")))
         (cl-assert (org-fold-folded-p tab))
         (font-lock-ensure)
         (cl-assert (org-fold-folded-p tab))
         (let ((folded (list (get-text-property tab 'display) (probe-presentation))))
           (goto-char (point-min))
           (org-fold-show-subtree)
           (cl-assert (not (org-fold-folded-p tab)))
           (font-lock-ensure)
           (list folded (list (get-text-property tab 'display) (probe-presentation)))))))))

(defun probe-special-snapshot (variant)
  (cl-letf (((symbol-function 'probe-fixture) (lambda (_) probe-syntax-fixture)))
    (probe-with-fixture
     1 variant
     (lambda ()
       (let ((tail (probe-position-of "tail link")))
         (syntax-ppss tail)
         (let ((snapshot
                (lambda ()
                  (list (probe-presentation)
                        (mapcar (lambda (word)
                                  (let* ((pos (probe-position-of word))
                                         (state (syntax-ppss pos)))
                                    (list (nth 0 state) (nth 3 state) (nth 4 state)
                                          (get-text-property pos 'face)
                                          (get-text-property pos 'syntax-table))))
                                '("bold" "tail link" "tail bold"))))))
           (font-lock-ensure)
           (let ((initial (funcall snapshot)))
             (probe-edit (probe-position-of "SCHEME DOC"))
             (let ((edited (funcall snapshot)))
               (setq-local org-texmacs--font-lock-enabled nil)
               (font-lock-ensure)
               (cl-assert (not (text-property-not-all
                                (point-min) (point-max) 'org-texmacs--font-lock-owner nil)))
               (list initial edited (funcall snapshot))))))))))

(defun probe-in-place-micro (backend count)
  (with-temp-buffer
    (delay-mode-hooks (org-mode))
    (let ((payload "(concat (rsub \"badge\") (frac \"amber\" (concat \"rack\" (rsub \"blue\"))))")
          (render (if (eq backend 'direct) #'probe-direct-scheme #'probe-in-place-scheme))
          (probe-in-place-kind 'full)
          spans times)
      (dotimes (_ count)
        (insert "\n")
        (let ((begin (point)))
          (insert payload)
          (push (cons begin (point)) spans)))
      (cl-labels ((batch ()
                    (probe-direct-request
                     (lambda ()
                       (with-silent-modifications
                         (dolist (span spans)
                           (org-unfontify-region (car span) (cdr span))
                           (funcall render (car span) (cdr span))))))))
        (dotimes (_ 5) (batch))
        (garbage-collect)
        (dotimes (_ 40)
          (let ((start (float-time)))
            (batch)
            (push (* 1000 (- (float-time) start)) times))))
      (princ (format "render-only/%s spans=%d ms=%.3f/%.3f\n"
                     backend count (probe-percentile times .5) (probe-percentile times .95))))))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region)
                                (getenv "PROBE_SOURCE")))
(advice-add 'org-texmacs--worker-request :before #'probe-no-worker)
(load (getenv "PROBE_EDITING_TESTS") nil t)
(probe-load-scheme-configuration)
(princ "Standard scheme-mode; 40 samples after 5 warmups; median/p95\n")

(let ((direct (probe-with-backend 'direct (lambda () (probe-special-snapshot 'direct)))))
  (probe-with-in-place 'keywords
    (lambda ()
      (let ((keyword (probe-special-snapshot 'keywords)))
        (princ (format "keywords-only special snapshot parity=%S\n" (equal direct keyword))))))
  (probe-with-in-place 'full
    (lambda ()
      (advice-add 'org-texmacs--font-lock-scheme :around #'probe-syntax-state-guard)
      (unwind-protect
          (probe-run-check 'special-snapshot-and-org-state
            (lambda () (cl-assert (equal direct (probe-special-snapshot 'in-place)))))
        (advice-remove 'org-texmacs--font-lock-scheme #'probe-syntax-state-guard)))))

(let ((direct (probe-with-backend 'direct (lambda () (probe-semantic-snapshot 'direct)))))
  (probe-with-in-place 'full
    (lambda ()
      (probe-run-check 'complex-property-parity
        (lambda () (cl-assert (equal direct (probe-semantic-snapshot 'in-place))))))))

(dolist (kind '(direct in-place))
  (let (probe-locality-changes)
    (let ((run (lambda ()
                 (advice-add 'org-texmacs--font-lock-scheme :around #'probe-check-locality)
                 (unwind-protect (probe-special-snapshot kind)
                   (advice-remove 'org-texmacs--font-lock-scheme #'probe-check-locality)))))
      (if (eq kind 'direct) (probe-with-backend 'direct run) (probe-with-in-place 'full run)))
    (princ (format "org-variable-locality/%s=%S\n" kind (nreverse probe-locality-changes)))))

(probe-run-check
 'tab-and-fold-diagnostic
 (lambda ()
   (let ((direct (probe-with-backend 'direct #'probe-tab-and-fold-snapshot))
         (in-place (probe-with-in-place 'full #'probe-tab-and-fold-snapshot)))
     (princ (format "tab-and-fold property-parity=%S tab-display-direct=%S tab-display-in-place=%S\n"
                    (equal direct in-place) (mapcar #'car direct) (mapcar #'car in-place))))))

(dolist (backend '(direct in-place))
  (dolist (count '(1 28)) (probe-in-place-micro backend count)))
(probe-with-backend 'direct (lambda () (probe-local 10 'direct probe-cases)))
(probe-with-in-place 'full (lambda () (probe-local 10 'in-place probe-cases)))
(let ((direct (probe-with-backend 'direct (lambda () (probe-backend-counts 'direct))))
      (in-place (probe-with-in-place 'full (lambda () (probe-backend-counts 'in-place)))))
  (princ (format "refresh/direct=%S\nrefresh/in-place=%S\n" direct in-place))
  (probe-run-check
   'complex-refresh-parity
   (lambda ()
     (cl-assert (equal (mapcar (lambda (row) (cl-subseq row 0 3)) direct)
                       (mapcar (lambda (row) (cl-subseq row 0 3)) in-place)))
     (cl-assert (cl-every (lambda (row) (= 28 (nth 2 row))) in-place)))))
(probe-with-in-place 'full
  (lambda ()
    (probe-run-check 'inline-lifecycle #'probe-inline-lifecycle)
    (probe-run-check 'native-and-expansion #'probe-native-expansion)
    (let* ((selector '(and "^org-texmacs-font-lock-"
                           (not "^org-texmacs-font-lock-\\(existing-buffer-fresh-load\\|jit-region-extension\\|scheme-mode-failure\\)$")))
           (stats (ert-run-tests-batch selector)))
      (cl-incf probe-errors (ert-stats-completed-unexpected stats))
      (princ (format "retained-in-process-ert unexpected=%d\n" (ert-stats-completed-unexpected stats))))))
;; A failed parity check is an experimental outcome, preserved with its trace.
(princ (format "experimental-failures=%d\n" probe-errors))
