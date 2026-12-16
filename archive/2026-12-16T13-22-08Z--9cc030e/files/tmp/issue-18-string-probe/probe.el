;;; probe.el --- Host face with lexical STM string highlighting -*- lexical-binding: t; -*-

(defconst probe-stm-quote-or-escape (regexp-opt '("\"" "\\")))

(defun probe-uniform-stm (begin end)
  (font-lock-append-text-property begin end 'face 'org-block))

(defun probe-string-stm (begin end)
  (probe-uniform-stm begin end)
  (save-excursion
    (save-match-data
      (save-restriction
        (narrow-to-region begin end)
        (with-syntax-table org-texmacs--fragment-object-syntax-table
          (let ((parse-sexp-lookup-properties nil)
                (parse-sexp-ignore-comments nil))
            (goto-char begin)
            (while (re-search-forward probe-stm-quote-or-escape end t)
              (let ((opening (match-beginning 0)))
                (if (eq (char-after opening) ?\\)
                    (goto-char (min end (1+ (point))))
                  (let ((closing (condition-case nil (scan-sexps opening 1) (scan-error nil))))
                    (if closing
                        (progn
                          (font-lock-prepend-text-property opening closing 'face 'font-lock-string-face)
                          (goto-char closing))
                      ;; Keep earlier complete strings in a native body.
                      (goto-char end))))))))))))

(defun probe-with-string-backend (backend run)
  (if (eq backend 'direct)
      (probe-with-backend 'direct run)
    (probe-with-matcher
     'both
     (lambda ()
       (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme)
                  (if (eq backend 'strings) #'probe-string-stm #'probe-uniform-stm)))
         (funcall run))))))

(defun probe-string-ranges (begin end)
  (let ((position begin) ranges)
    (while (< position end)
      (let ((next (next-single-property-change position 'face nil end)))
        (when (memq 'font-lock-string-face (ensure-list (get-text-property position 'face)))
          (push (cons position next) ranges))
        (setq position next)))
    (nreverse ranges)))

(defun probe-lexical-strings ()
  (let* ((strings (list "\"\"" "\"paren ( )\""
                        (concat "\"odd " (make-string 3 ?\\) "\" quoted\"")
                        (concat "\"even " (make-string 2 ?\\) "\"")
                        "\"across\nlines\"" "\"ordinary ; ))\""))
         (text (concat "(concat " (mapconcat #'identity strings " ") ")"))
         (unfinished "\"not-closed"))
    ;; Assemble independent expected ranges from the fixture pieces, so the
    ;; oracle does not use the candidate's quote scanner.
    (with-temp-buffer
      (org-mode)
      (insert "Outside. " text " " unfinished " after")
      (let* ((begin (1+ (length "Outside. ")))
             (end (+ begin (length text) 1 (length unfinished)))
             (cursor (+ begin (length "(concat ")))
             (table (syntax-table))
             (tick (buffer-chars-modified-tick))
             expected)
        (dolist (string strings)
          (push (cons cursor (+ cursor (length string))) expected)
          (setq cursor (+ cursor (length string) 1)))
        ;; Poison a delimiter's existing syntax property. The lexical pass
        ;; must use its own syntax table, then leave the source property alone.
        (let ((quote (caar (last expected))))
          (with-silent-modifications
            (put-text-property quote (1+ quote) 'syntax-table (string-to-syntax "."))
            (probe-string-stm begin end))
          (cl-assert (equal (get-text-property quote 'syntax-table) (string-to-syntax "."))))
        (cl-assert (equal (nreverse expected) (probe-string-ranges begin end)))
        (cl-assert (eq table (syntax-table)))
        (cl-assert (= tick (buffer-chars-modified-tick)))
        (cl-assert (null (get-text-property end 'face)))))))

(defun probe-string-snapshot (backend)
  (probe-with-fixture
   5 backend
   (lambda ()
     (font-lock-ensure)
     (let ((initial (probe-string-ranges (point-min) (point-max))))
       (dolist (entry probe-cases) (probe-edit (probe-position (cadr entry) 5)))
       (list initial (probe-string-ranges (point-min) (point-max)))))))

(defun probe-string-broken-native ()
  (org-texmacs-test--with-font-lock
      "Before.\n#+begin_texmacs\n(concat \"CLOSED\" \"UNFINISHED\n#+end_texmacs\nAfter.\n"
    (should (org-texmacs-test--font-lock-string-p "CLOSED"))
    (should-not (org-texmacs-test--font-lock-string-p "UNFINISHED"))
    (should-not (org-texmacs-test--font-lock-string-p "After"))))

(defun probe-string-fold-and-disable ()
  (org-texmacs-test--with-font-lock
      "* Outer\n** Inner\nBefore OUTSIDE $(math \"INSIDE\")$ after.\n\n| $(math \"CELL\")$ |\n"
    (let ((outside (probe-position-of "OUTSIDE")) (inside (probe-position-of "INSIDE")))
      (with-silent-modifications (put-text-property outside (1+ outside) 'display "foreign"))
      (goto-char (probe-position-of "** Inner"))
      (org-fold-hide-subtree)
      (font-lock-ensure)
      (should (org-fold-folded-p inside))
      (org-fold-show-subtree)
      (should-not (org-fold-folded-p inside))
      (should (org-texmacs-test--font-lock-string-p "INSIDE"))
      (should-not (org-texmacs-test--font-lock-string-p "CELL"))
      (setq-local org-texmacs--font-lock-enabled nil)
      (font-lock-ensure)
      (should-not (org-texmacs-test--font-lock-string-p "INSIDE"))
      (should-not (get-text-property inside 'syntax-table))
      (should (equal (get-text-property outside 'display) "foreign")))))

(defun probe-string-native-expansion ()
  (org-texmacs-test--with-font-lock
      "Prose anchor.\n\n#+begin_equation*\n(math \"BLOCK_FIRST\")\n#+end_equation*\n\nInline $(math \"INLINE_TAIL\")$.\n\n#+begin_table\n#+begin_texmacs\n(math \"WRAPPED\")\n#+end_texmacs\n#+end_table\n\nOutside.\n"
    (let ((position (probe-position-of "BLOCK_FIRST")))
      (probe-edit position)
      (should (org-texmacs-test--font-lock-string-p "ALOCK_FIRST")))
    (let* ((target (probe-position-of "WRAPPED"))
           (start (probe-position-of "anchor"))
           (font-lock-extend-region-functions
            (append font-lock-extend-region-functions
                    (list (lambda ()
                            (when (< font-lock-end target)
                              (setq font-lock-end target)
                              t))))))
      (probe-edit start))
    (dolist (word '("ALOCK_FIRST" "INLINE_TAIL" "WRAPPED"))
      (let ((position (probe-position-of word)))
        (should (get-text-property position 'fontified))
        (should-not (get-text-property position 'syntax-table))
        (should (org-texmacs-test--font-lock-string-p word))))))

(defun probe-edit-roundtrips (backend)
  (let ((payload "(math \"PAYLOAD-ORIGINAL\n literal\")"))
    (dolist (carrier '(("$" . "$") ("\\(" . "\\)")
                       ("#+begin_texmacs\n" . "\n#+end_texmacs")
                       ("#+begin_equation\n" . "\n#+end_equation")
                       ("#+begin_equation*\n" . "\n#+end_equation*")))
      (let ((original (concat "Before.\n\n" (car carrier) payload (cdr carrier) "\n\nAfter.\n"))
            (editor-payload (if (string-prefix-p "#+begin_" (car carrier))
                                (concat payload "\n") payload)))
        (org-texmacs-test--with-edit-source original
          (rename-buffer (generate-new-buffer-name "STM lightweight edit source"))
          (setq-local major-mode-remap-alist '((scheme-mode . org-texmacs-test-scheme-mode)))
          (let ((noninteractive nil)) (font-lock-mode 1))
          (font-lock-ensure)
          (let ((position (probe-position-of "PAYLOAD-ORIGINAL")))
            (should (eq (not (null (org-texmacs-test--font-lock-string-p "PAYLOAD-ORIGINAL")))
                        (eq backend 'strings)))
            (should-not (get-text-property position 'syntax-table))
            (goto-char position)
            (call-interactively (key-binding (kbd "C-c '")))
            (setq editor (current-buffer))
            (should (eq major-mode 'org-texmacs-test-scheme-mode))
            (should (equal editor-payload (buffer-string)))
            (org-edit-src-exit)
            (should (eq (current-buffer) source))
            (should (equal original (buffer-substring-no-properties (point-min) (point-max))))
            (goto-char position)
            (org-edit-special)
            (setq editor (current-buffer))
            (goto-char (point-min))
            (search-forward "PAYLOAD-ORIGINAL")
            (replace-match "PAYLOAD-SAVED" t t)
            (cl-letf (((symbol-function 'save-buffer) #'ignore)) (org-edit-src-save))
            (switch-to-buffer source)
            (should (equal (string-replace "PAYLOAD-ORIGINAL" "PAYLOAD-SAVED" original)
                           (buffer-substring-no-properties (point-min) (point-max))))
            (switch-to-buffer editor)
            (erase-buffer)
            (insert "(math \"discard\")")
            (org-edit-src-abort)
            (should (eq (current-buffer) source))
            (font-lock-ensure)
            (should (equal (string-replace "PAYLOAD-ORIGINAL" "PAYLOAD-SAVED" original)
                           (buffer-substring-no-properties (point-min) (point-max))))
            (princ (format "edit/%s %S open, remap, no-change exit, save, abort\n"
                           backend (car carrier)))))))))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region) (getenv "PROBE_SOURCE")))
(advice-add 'org-texmacs--worker-request :before #'probe-no-worker)
(load (getenv "PROBE_EDITING_TESTS") nil t)
(princ "40 timed edits after 5 warmups; median/p95; counts traced separately\n")

(probe-run-check 'string-ranges-and-source-isolation #'probe-lexical-strings)
(probe-with-string-backend 'strings
  (lambda ()
    (probe-run-check 'native-unterminated-string #'probe-string-broken-native)
    (probe-run-check 'fold-table-and-disable #'probe-string-fold-and-disable)
    (probe-run-check 'delete-restore-inline-carrier #'probe-inline-lifecycle)
    (probe-run-check 'native-expansion #'probe-string-native-expansion)))
(dolist (backend '(uniform strings))
  (probe-with-string-backend backend
    (lambda () (probe-run-check (list backend 'source-edit) (lambda () (probe-edit-roundtrips backend))))))
(let ((direct (probe-with-string-backend 'direct (lambda () (probe-string-snapshot 'direct)))))
  (probe-with-string-backend 'strings
    (lambda ()
      (probe-run-check 'complex-string-face-parity
        (lambda () (cl-assert (equal direct (probe-string-snapshot 'strings))))))))

;; Rotate order for a second independently warmed set of buffers.
(dolist (order '((direct uniform strings) (strings uniform direct)))
  (princ (format "measurement order=%S\n" order))
  (dolist (backend order)
    (probe-with-string-backend backend (lambda () (probe-local 10 backend probe-cases)))))
(let ((direct (probe-with-string-backend 'direct (lambda () (probe-backend-counts 'direct)))))
  (princ (format "refresh/direct=%S\n" direct))
  (dolist (backend '(uniform strings))
    (let ((rows (probe-with-string-backend backend (lambda () (probe-backend-counts backend)))))
      (princ (format "refresh/%s=%S\n" backend rows))
      (probe-run-check (list backend 'complex-refresh-parity)
        (lambda ()
          (cl-assert (equal (mapcar (lambda (row) (cl-subseq row 0 3)) direct)
                            (mapcar (lambda (row) (cl-subseq row 0 3)) rows)))
          (dolist (row rows)
            (cl-assert (= 28 (nth 2 row)))
            (cl-assert (= 0 (nth 3 row) (nth 4 row)))))))))
(princ (format "experimental-failures=%d\n" probe-errors))
(cl-assert (zerop probe-errors))
