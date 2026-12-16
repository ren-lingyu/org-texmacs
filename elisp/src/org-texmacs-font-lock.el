;;; org-texmacs-font-lock.el --- Embedded STM presentation -*- lexical-binding: t; package-lint-main-file: "org-texmacs.el"; -*-

;; Copyright (C) 2026 aRenCoco
;; SPDX-License-Identifier: GPL-3.0-or-later

;;; Commentary:

;; Present native STM block bodies and recognized paragraph fragments with an Org face and STM string highlighting.
;; All entry points and the default-on override are internal.

;;; Code:

(require 'cl-lib)
(require 'org-texmacs-fragment-object)
(require 'org-src)

(defvar font-lock-beg)
(defvar font-lock-end)

(defvar-local org-texmacs--font-lock-enabled t
  "Non-nil means present STM regions using an Org face and STM string highlighting.
This is an internal override, not a user option.  Set the default binding
before loading to suppress automatic presentation globally, or set a local
binding to nil in an Org buffer.  Changes schedule normal refontification.
This does not enable Font Lock itself or change accepted export syntax.")

(defvar-local org-texmacs--font-lock-installed nil
  "Whether STM presentation is installed in the current buffer.")

(defvar-local org-texmacs--font-lock-dirty nil
  "Markers delimiting an old owned context affected by a character edit.")

(defun org-texmacs--font-lock-contexts (begin end)
  "Return paragraph and native STM block contexts between BEGIN and END.
Each entry is (TYPE BEGIN END CONTENTS-BEGIN CONTENTS-END).  Use Org's
local element lookup, not a full-source copy or export discovery request."
  (save-excursion
    (goto-char begin)
    (let (contexts)
      (while (< (point) end)
        (let*
            ((position (point))
             (node (org-element-at-point))
             ;; Org may see markup-shaped STM text as a nested block.
             (block
              (cl-find-if
               #'org-texmacs--native-body-kind
               (reverse (org-element-lineage node nil t))))
             (type (org-element-type node))
             (target
              (cond
               (block
                block)
               ((eq type 'paragraph)
                node)
               ((memq type '(plain-list item footnote-definition))
                (save-excursion
                  (end-of-line)
                  (org-element-lineage
                   (org-element-context) '(paragraph) t)))))
             (next (and node (org-element-property :end node))))
          (cond
           (target
            (let ((b (org-element-property :begin target))
                  (e (org-element-property :end target))
                  (cb (org-element-property :contents-begin target))
                  (ce (org-element-property :contents-end target)))
              (when (and b
                         e cb ce (< b end) (< begin e)
                         (< (max (point-min) cb)
                            (min (point-max) ce)))
                (push (list
                       (if (eq target block)
                           'block
                         'paragraph)
                       (max (point-min) b)
                       (min (point-max) e)
                       (max (point-min) cb)
                       (min (point-max) ce))
                      contexts))
              (goto-char
               (min (point-max)
                    (max (1+ position) (or e position))))))
           ((memq
             type
             '(src-block
               example-block
               export-block
               fixed-width
               table
               keyword
               comment
               comment-block))
            (goto-char
             (min (point-max)
                  (max (1+ position) (or next position)))))
           (t
            (forward-line 1)))
          (when (= position (point))
            (goto-char end))))
      (nreverse contexts))))

(defun org-texmacs--font-lock-owned-bounds (begin end)
  "Return bounds of old owned contexts touching BEGIN or END, or nil."
  (let (bounds)
    (dolist (position (list begin (max begin (1- end))))
      (when (and (< position (point-max))
                 (get-text-property
                  position 'org-texmacs--font-lock-owner))
        (let ((b
               (or (previous-single-property-change
                    (1+ position) 'org-texmacs--font-lock-owner
                    nil (point-min))
                   (point-min)))
              (e
               (or (next-single-property-change
                    position 'org-texmacs--font-lock-owner
                    nil (point-max))
                   (point-max))))
          (setq bounds
                (if bounds
                    (cons (min b (car bounds)) (max e (cdr bounds)))
                  (cons b e))))))
    bounds))

(defun org-texmacs--font-lock-extend ()
  "Extend fontification to complete current and previously owned contexts."
  (let ((begin font-lock-beg)
        (end font-lock-end)
        (old
         (org-texmacs--font-lock-owned-bounds
          font-lock-beg font-lock-end)))
    (when old
      (setq
       font-lock-beg (min font-lock-beg (car old))
       font-lock-end (max font-lock-end (cdr old))))
    (when (and org-texmacs--font-lock-enabled
               org-src-fontify-natively)
      (dolist (context
               (org-texmacs--font-lock-contexts
                font-lock-beg font-lock-end))
        (setq
         font-lock-beg (min font-lock-beg (nth 1 context))
         font-lock-end (max font-lock-end (nth 2 context)))))
    (or (/= begin font-lock-beg) (/= end font-lock-end))))

(defun org-texmacs--font-lock-paragraph-spans (begin end)
  "Return STM payload bounds in the Org paragraph from BEGIN to END.
Use local Org object parsing and allow incomplete carriers during editing."
  (when (save-excursion
          (goto-char begin)
          (re-search-forward (regexp-opt '("$(" "\\((")) end t))
    (org-texmacs--call-with-ast-context
     (lambda ()
       (org-element-map
        (org-element--parse-objects
         begin end nil (org-element-restriction 'paragraph))
        'stm-fragment
        (lambda (node)
          (let* ((carrier (org-element-begin node))
                 (start
                  (+ carrier
                     (if (eq (char-after carrier) ?$)
                         1
                       2))))
            (cons
             start
             (+ start
                (length (org-element-property :stm-source node))))))))
     t)))

(defconst org-texmacs--font-lock-quote-or-escape
  (regexp-opt '("\"" "\\")))

(defun org-texmacs--font-lock-present (begin end)
  "Apply the Org block face and lexical STM string faces from BEGIN to END."
  (font-lock-append-text-property begin end 'face 'org-block)
  (save-excursion
    (save-match-data
      (save-restriction
        (narrow-to-region begin end)
        (with-syntax-table org-texmacs--fragment-object-syntax-table
          (let ((parse-sexp-lookup-properties nil)
                (parse-sexp-ignore-comments nil))
            (goto-char begin)
            (while (re-search-forward
                    org-texmacs--font-lock-quote-or-escape
                    end t)
              (let ((opening (match-beginning 0)))
                (if (eq (char-after opening) ?\\)
                    (goto-char (min end (1+ (point))))
                  (let ((closing
                         (condition-case nil
                             (scan-sexps opening 1)
                           (scan-error
                            nil))))
                    (if closing
                        (progn
                          (font-lock-prepend-text-property
                           opening
                           closing
                           'face
                           'font-lock-string-face)
                          (goto-char closing))
                      ;; Keep earlier complete strings in a native body.
                      (goto-char end))))))))))))

(defconst org-texmacs--font-lock-inline-prefix
  (regexp-opt '("$(" "\\((")))
(defconst org-texmacs--font-lock-candidate
  (concat
   org-texmacs--font-lock-inline-prefix
   "\\|^[ \t]*#\\+begin_\\(?:texmacs\\|equation\\*?\\)\\(?:[ \t]\\|$\\)"))

(defun org-texmacs--font-lock-paint-context (context begin limit)
  "Present payloads of CONTEXT wholly within BEGIN and LIMIT."
  (let* ((kind (car context))
         (cb (nth 3 context))
         (ce (nth 4 context))
         (spans
          (if (eq kind 'block)
              (list (cons cb ce))
            (org-texmacs--font-lock-paragraph-spans cb ce)))
         (visible-spans
          (cl-remove-if-not
           (lambda (span)
             (and (<= begin (car span)) (<= (cdr span) limit)))
           spans)))
    (when visible-spans
      (with-silent-modifications
        (dolist (span visible-spans)
          (org-unfontify-region (car span) (cdr span))
          (org-texmacs--font-lock-present (car span) (cdr span)))
        (put-text-property
         (nth 1 context)
         (nth 2 context)
         'org-texmacs--font-lock-owner
         (list t))))))

(defun org-texmacs--font-lock-context-at (position limit)
  "Return the eligible STM context at POSITION before LIMIT."
  (when (< position limit)
    (car (org-texmacs--font-lock-contexts position (1+ position)))))

(defun org-texmacs--font-lock-match (limit)
  "Present STM payloads within the Org Font Lock range ending at LIMIT."
  (when (and org-texmacs--font-lock-enabled org-src-fontify-natively)
    (let ((begin (point)))
      (save-match-data
        (cl-labels
         ((visit
           (context)
           (when context
             (save-excursion
               (org-texmacs--font-lock-paint-context
                context begin limit))
             (goto-char (min limit (max (point) (nth 2 context)))))))
         ;; A refresh can start inside a native block, past its opener.
         (let ((first
                (org-texmacs--font-lock-context-at begin limit)))
           (when (eq (car first) 'block)
             (visit first)))
         (while (let ((case-fold-search t))
                  (re-search-forward org-texmacs--font-lock-candidate
                                     limit
                                     t))
           (visit
            (org-texmacs--font-lock-context-at
             (match-beginning 0) limit)))))))
  ;; This rule applies its own faces and completes the range in one pass.
  nil)

(defun org-texmacs--font-lock-before-change (begin end)
  "Remember owned context bounds before an edit between BEGIN and END."
  (let ((bounds
         (org-texmacs--font-lock-owned-bounds
          (max (point-min) (1- begin)) (min (point-max) (1+ end)))))
    (when bounds
      (setq org-texmacs--font-lock-dirty
            (cons
             (copy-marker (car bounds))
             (copy-marker (cdr bounds) t))))))

(defun org-texmacs--font-lock-after-change (begin end _old-length)
  "Invalidate old owned context and newly changed text between BEGIN and END."
  (when org-texmacs--font-lock-dirty
    (let ((b (car org-texmacs--font-lock-dirty))
          (e (cdr org-texmacs--font-lock-dirty)))
      (setq org-texmacs--font-lock-dirty nil)
      (when font-lock-mode
        (font-lock-flush
         (max (point-min) (min begin (marker-position b)))
         (min (point-max) (max end (marker-position e)))))
      (set-marker b nil)
      (set-marker e nil))))

(defun org-texmacs--font-lock-teardown ()
  "Remove presentation ownership when leaving Org mode."
  (when org-texmacs--font-lock-installed
    (font-lock-remove-keywords nil '((org-texmacs--font-lock-match)))
    (save-restriction
      (widen)
      (with-silent-modifications
        (org-unfontify-region (point-min) (point-max))
        (remove-text-properties
         (point-min)
         (point-max)
         '(org-texmacs--font-lock-owner nil))))
    (when org-texmacs--font-lock-dirty
      (set-marker (car org-texmacs--font-lock-dirty) nil)
      (set-marker (cdr org-texmacs--font-lock-dirty) nil))
    (setq
     org-texmacs--font-lock-dirty nil
     org-texmacs--font-lock-installed nil)))

(defun org-texmacs--font-lock-setup ()
  "Install local STM presentation as a late Org Font Lock rule."
  (when (and (derived-mode-p 'org-mode)
             (not org-texmacs--font-lock-installed))
    (font-lock-set-defaults)
    (setq-local org-texmacs--font-lock-installed t)
    (font-lock-add-keywords nil '((org-texmacs--font-lock-match))
                            'append)
    (setq-local font-lock-extra-managed-props
                (cons
                 'org-texmacs--font-lock-owner
                 font-lock-extra-managed-props))
    (add-hook 'font-lock-extend-region-functions
              #'org-texmacs--font-lock-extend
              t
              t)
    (add-hook
     'before-change-functions #'org-texmacs--font-lock-before-change
     t t)
    (add-hook
     'after-change-functions #'org-texmacs--font-lock-after-change
     t t)
    (add-hook
     'change-major-mode-hook #'org-texmacs--font-lock-teardown
     nil t)
    (when font-lock-mode
      (font-lock-flush))))

(defun org-texmacs--font-lock-variable-changed
    (_symbol _value operation where)
  "Schedule refresh after an override/configuration change.
OPERATION is the variable watcher operation and WHERE is its buffer or nil.
Only invalidate here: watchers run before the new binding becomes visible."
  (when (memq operation '(set let unlet makunbound))
    (dolist (buffer
             (if (bufferp where)
                 (list where)
               (buffer-list)))
      (with-current-buffer buffer
        (when (and org-texmacs--font-lock-installed font-lock-mode)
          (save-restriction
            (widen)
            (font-lock-flush)))))))

(add-hook 'org-mode-hook #'org-texmacs--font-lock-setup)
(add-variable-watcher
 'org-texmacs--font-lock-enabled
 #'org-texmacs--font-lock-variable-changed)

;; Loading the package also covers existing Org buffers.  Private parsing
;; views created with delayed mode hooks never install presentation machinery.
(dolist (buffer (buffer-list))
  (with-current-buffer buffer
    (when (derived-mode-p 'org-mode)
      (org-texmacs--font-lock-setup))))

(provide 'org-texmacs-font-lock)

;;; org-texmacs-font-lock.el ends here
