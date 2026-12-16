;;; probe.el --- Direct Scheme property lifecycle audit -*- lexical-binding: t; -*-

(defconst audit-presentation '(face font-lock-face syntax-table composition display audit-managed
                                  font-lock-multiline font-lock-fontified fontified
                                  org-src-invisible invisible org-texmacs--font-lock-owner))
(defconst audit-managed-marker '(font-lock-face display audit-managed))
(defconst audit-property-source
  "* Property lifecycle\nBefore and OUTSIDE. $(math \"AUDIT-MARK\")$ tail.\n\nAdjacent $(math \"NEIGHBOR\")$.\n")
(defconst audit-tab-source "* Tab case\n#+begin_texmacs\n(concat\n  \t\"TAB-VALUE\")\n#+end_texmacs\n\nOUTSIDE.\n")
(defconst audit-fold-source
  "* Outer\n** Inner\n#+begin_texmacs\n(math \"AUDIT-HIDE\")\n#+end_texmacs\n\nKEEP-VISIBLE.\n")

(defun audit-keyword (limit)
  (when (re-search-forward "AUDIT-\\(?:MARK\\|HIDE\\)" limit t)
    (let ((begin (match-beginning 0)) (end (match-end 0)))
      (if (equal (match-string-no-properties 0) "AUDIT-HIDE")
          (put-text-property begin end 'invisible 'audit-scheme-hidden)
        (add-text-properties begin end
                             '(audit-managed from-scheme font-lock-face font-lock-warning-face
                                             display "from-scheme"))
        (compose-region begin end "A")))
    t))

(define-derived-mode audit-scheme-mode scheme-mode "Audit Scheme"
  (setq-local font-lock-extra-managed-props
              (append '(audit-managed display composition invisible) font-lock-extra-managed-props))
  (add-to-invisibility-spec 'audit-scheme-hidden)
  (font-lock-add-keywords nil '((audit-keyword)) 'append))

(defun audit-broken-mode () (error "Intentional Scheme mode failure in lifecycle audit"))

(defun audit-with-source (source mode run)
  (with-temp-buffer
    (rename-buffer (generate-new-buffer-name "STM property lifecycle audit"))
    (org-mode)
    (setq-local org-src-fontify-natively t)
    (when mode
      (setq-local major-mode-remap-alist (list (cons 'scheme-mode mode))))
    (insert source)
    (buffer-enable-undo)
    (let ((noninteractive nil)) (font-lock-mode 1))
    (cl-assert jit-lock-mode)
    (funcall run)))

(defun audit-props-at (position)
  (cl-loop for name in audit-presentation
           for value = (get-text-property position name)
           when value collect (cons name (if (eq name 'syntax-table) t value))))

(defun audit-show (label position)
  (princ (format "%s props=%S\n" label (audit-props-at position))))

(defun audit-bounds ()
  (let* ((start (probe-position-of "$(math \"AUDIT-MARK\")$"))
         (result (org-texmacs--fragment-object-scan start (point-max))))
    (cons (1+ start) (1- (car result)))))

(defun audit-check-emission (position)
  (cl-assert (eq (get-text-property position 'audit-managed) 'from-scheme))
  (cl-assert (eq (get-text-property position 'font-lock-face) 'font-lock-warning-face))
  (cl-assert (equal (get-text-property position 'display) "from-scheme"))
  (cl-assert (get-text-property position 'composition)))

(defun audit-lifecycle (backend operation)
  (probe-with-backend
   backend
   (lambda ()
     (audit-with-source
      audit-property-source 'audit-scheme-mode
      (lambda ()
        (let ((mark (probe-position-of "AUDIT-MARK"))
              (outside (probe-position-of "OUTSIDE"))
              (neighbor (probe-position-of "NEIGHBOR"))
              (bounds (audit-bounds))
              (text (buffer-substring-no-properties (point-min) (point-max)))
              (tick (buffer-chars-modified-tick)))
          (put-text-property outside (1+ outside) 'display "other-owner")
          (font-lock-ensure)
          (cl-assert (= tick (buffer-chars-modified-tick)))
          (cl-assert (equal text (buffer-substring-no-properties (point-min) (point-max))))
          (audit-check-emission mark)
          (cl-assert (get-text-property neighbor 'syntax-table))
          (audit-show (format "%s/%s before" backend operation) mark)
          (pcase operation
            ('unfontify (font-lock-unfontify-region (car bounds) (cdr bounds)))
            ('delete-close
             (goto-char (cdr bounds))
             (cl-assert (eq (char-after) ?$))
             (delete-char 1)
             (font-lock-ensure))
            ('disable
             (setq-local org-texmacs--font-lock-enabled nil)
             (font-lock-ensure))
            ('font-lock-off (font-lock-mode -1))
            ('mode-change (text-mode))
            ('mode-error
             (setq-local major-mode-remap-alist '((scheme-mode . audit-broken-mode)))
             (font-lock-flush)
             (cl-letf (((symbol-function 'backtrace-to-string)
                        (lambda (&rest _) "Intentional Scheme mode failure in lifecycle audit")))
               (font-lock-ensure))))
          (audit-show (format "%s/%s after" backend operation) mark)
          (princ (format "outside/display=%S neighbor/syntax=%S\n"
                         (get-text-property outside 'display)
                         (not (null (get-text-property (probe-position-of "NEIGHBOR") 'syntax-table)))))
          (cl-assert (equal (get-text-property outside 'display) "other-owner"))
          (when (eq operation 'unfontify)
            (font-lock-flush (car bounds) (cdr bounds))
            (font-lock-ensure)
            (audit-check-emission mark)
            (audit-show (format "%s/%s redraw" backend operation) mark))))))))

(defun audit-broad-managed-control ()
  (probe-with-backend
   'direct
   (lambda ()
     (audit-with-source
      audit-property-source 'audit-scheme-mode
      (lambda ()
        (let ((outside (probe-position-of "OUTSIDE"))
              (mark (probe-position-of "AUDIT-MARK")))
          (font-lock-ensure)
          (audit-check-emission mark)
          (with-silent-modifications
            (put-text-property outside (1+ outside) 'display "other-owner"))
          (setq-local font-lock-extra-managed-props
                      (append audit-managed-marker font-lock-extra-managed-props))
          (font-lock-unfontify-region (point-min) (point-max))
          (audit-show "broad-managed/unfontify" mark)
          (princ (format "broad-managed outside/display=%S\n" (get-text-property outside 'display)))
          (cl-assert (cl-every (lambda (p) (null (get-text-property mark p))) audit-managed-marker))
          (cl-assert (null (get-text-property outside 'display)))))))))

(defun audit-owned-cleanup (original begin end)
  ;; Narrow proof of ownership-aware removal, using emitted values recorded
  ;; over one known test range. This is not a production integration.
  (let ((position begin))
    (with-silent-modifications
      (while (< position end)
        (let ((owned (get-text-property position 'audit-owned-properties)))
          (dolist (entry owned)
            (when (equal (get-text-property position (car entry)) (cdr entry))
              (remove-list-of-text-properties position (1+ position) (list (car entry))))))
        (cl-incf position))
      (remove-list-of-text-properties begin end '(audit-owned-properties))))
  (funcall original begin end))

(defun audit-scoped-managed-control ()
  (probe-with-backend
   'direct
   (lambda ()
     (audit-with-source
      audit-property-source 'audit-scheme-mode
      (lambda ()
        (let ((outside (probe-position-of "OUTSIDE"))
              (mark (probe-position-of "AUDIT-MARK")))
          (font-lock-ensure)
          (audit-check-emission mark)
          (with-silent-modifications
            (put-text-property mark (+ mark (length "AUDIT-MARK")) 'audit-owned-properties
                               (mapcar (lambda (prop) (cons prop (get-text-property mark prop)))
                                       audit-managed-marker))
            (put-text-property outside (1+ outside) 'display "other-owner")
            (put-text-property (1+ mark) (+ 2 mark) 'display "later-owner"))
          (let ((original font-lock-unfontify-region-function))
            (let ((font-lock-unfontify-region-function
                   (lambda (begin end) (audit-owned-cleanup original begin end))))
              (font-lock-unfontify-region (point-min) (point-max))))
          (audit-show "scoped-managed/unfontify" mark)
          (princ (format "scoped-managed outside/display=%S replaced/display=%S\n"
                         (get-text-property outside 'display) (get-text-property (1+ mark) 'display)))
          (cl-assert (cl-every (lambda (p) (null (get-text-property mark p))) audit-managed-marker))
          (cl-assert (equal (get-text-property outside 'display) "other-owner"))
          (cl-assert (equal (get-text-property (1+ mark) 'display) "later-owner"))))))))

(defun audit-tab (backend)
  (probe-with-backend
   backend
   (lambda ()
     (let ((org-src-content-indentation 2) (probe-fallback-count 0))
       (audit-with-source
        audit-tab-source nil
        (lambda ()
          (let ((tab (probe-position-of "\t")))
            (font-lock-ensure)
            (audit-show (format "%s/tab before" backend) tab)
            (princ (format "%s/tab fallbacks=%d\n" backend probe-fallback-count))
            (cl-assert (stringp (get-text-property tab 'display)))
            (when (eq backend 'direct) (cl-assert (> probe-fallback-count 0)))
            (setq-local org-texmacs--font-lock-enabled nil)
            (font-lock-ensure)
            (audit-show (format "%s/tab after-disable" backend) tab))))))))

(defun audit-fold-state (label position)
  (princ (format "%s raw-language=%S alias=%S spec=%S effective-hidden=%S org-fold=%S\n"
                 label (get-text-property position 'org-src-invisible)
                 (not (null (memq 'org-src-invisible (cdr (assq 'invisible char-property-alias-alist)))))
                 (not (null (memq 'audit-scheme-hidden buffer-invisibility-spec)))
                 (not (null (invisible-p position))) (org-fold-core-get-folding-spec 'all position))))

(defun audit-fold (backend)
  (probe-with-backend
   backend
   (lambda ()
     (let ((probe-fallback-count 0))
       (audit-with-source
        audit-fold-source 'audit-scheme-mode
        (lambda ()
          (let ((position (probe-position-of "AUDIT-HIDE"))
                (neighbor (probe-position-of "KEEP-VISIBLE")))
            (org-fold-show-all)
            (font-lock-ensure)
            (cl-assert (eq (get-text-property position 'org-src-invisible) 'audit-scheme-hidden))
            (when (eq backend 'direct) (cl-assert (> probe-fallback-count 0)))
            (audit-fold-state (format "%s/unfolded" backend) position)
            (goto-char (probe-position-of "** Inner"))
            (org-fold-hide-subtree)
            (goto-char (point-min))
            (org-fold-hide-subtree)
            (font-lock-ensure)
            (cl-assert (invisible-p position))
            (cl-assert (invisible-p neighbor))
            (audit-fold-state (format "%s/nested-fold" backend) position)
            (goto-char (point-min))
            (org-fold-show-subtree)
            (font-lock-ensure)
            (cl-assert (not (invisible-p neighbor)))
            (audit-fold-state (format "%s/unfolded-again" backend) position)
            (with-temp-buffer
              (org-mode)
              (insert "Separate Org buffer")
              (cl-assert (not (memq 'org-src-invisible (cdr (assq 'invisible char-property-alias-alist)))))
              (cl-assert (not (invisible-p (point-min)))))
            (setq-local org-texmacs--font-lock-enabled nil)
            (font-lock-ensure)
            (audit-fold-state (format "%s/unfolded-after-disable" backend) position))))))))

(defun audit-native-invisibility-control ()
  (audit-with-source
   "#\n(math \"AUDIT-HIDE\")\n" 'audit-scheme-mode
   (lambda ()
     (let ((position (probe-position-of "AUDIT-HIDE")))
       (org-src-font-lock-fontify-block "scheme" 3 (point-max))
       (audit-fold-state "Org Src called in its final destination" position)
       (cl-assert (invisible-p position))))))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region)
                                (getenv "PROBE_SOURCE")))
(advice-add 'org-texmacs--worker-request :before
            (lambda (&rest _) (error "Fontification called the native worker")))
(dolist (backend '(org-src direct))
  (dolist (operation '(unfontify delete-close disable font-lock-off mode-change mode-error))
    (probe-run-check (list backend operation) (lambda () (audit-lifecycle backend operation))))
  (probe-run-check (list backend 'tab) (lambda () (audit-tab backend)))
  (probe-run-check (list backend 'fold) (lambda () (audit-fold backend))))
(probe-run-check 'broad-managed-control #'audit-broad-managed-control)
(probe-run-check 'scoped-managed-control #'audit-scoped-managed-control)
(probe-run-check 'native-invisibility-control #'audit-native-invisibility-control)
(princ (format "audit-check-errors=%d\n" probe-errors))
(cl-assert (zerop probe-errors))
