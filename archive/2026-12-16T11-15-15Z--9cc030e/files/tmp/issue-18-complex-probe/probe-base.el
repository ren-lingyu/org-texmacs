;;; probe.el --- Isolated issue 18 measurements -*- lexical-binding: t; -*-

(require 'cl-lib)
(require 'ert)
(require 'org-texmacs)
(require 'scheme)

(defvar probe-staging nil)
(defvar probe-use-context-cache nil)
(defvar probe-context-cache nil)
(defvar probe-counts nil)
(defvar probe-context-ranges nil)
(defvar probe-bounds nil)

(defun probe-request (original &rest args)
  (let (probe-staging
        (probe-context-cache (and probe-use-context-cache (list nil))))
    (unwind-protect (apply original args)
      (when probe-staging (kill-buffer probe-staging)))))

(defun probe-walk-contexts (original begin end)
  (funcall original begin end))

(defun probe-reuse-contexts (original begin end)
  (if (null probe-context-cache)
      (funcall original begin end)
    (let* ((key (list (current-buffer) (buffer-chars-modified-tick)
                      (point-min) (point-max) begin end))
           (entry (assoc key (cdr probe-context-cache))))
      (if entry (cdr entry)
        (let ((contexts (probe-walk-contexts original begin end)))
          (push (cons key contexts) (cdr probe-context-cache))
          contexts)))))

(defun probe-stage-once (begin end)
  ;; Same helper, staging newline, language settings and property transfer.
  ;; Only the lifetime of the staging Org buffer changes.
  (let ((source (buffer-substring-no-properties begin end))
        (languages org-src-lang-modes)
        (remaps major-mode-remap-alist)
        result)
    (unless probe-staging
      (setq probe-staging (generate-new-buffer " *STM probe staging*"))
      (with-current-buffer probe-staging (delay-mode-hooks (org-mode))))
    (with-current-buffer probe-staging
      (erase-buffer)
      (insert "\n" source)
      (let ((org-src-lang-modes languages)
            (major-mode-remap-alist remaps)
            (buffer-invisibility-spec buffer-invisibility-spec)
            (char-property-alias-alist (copy-tree char-property-alias-alist)))
        (org-src-font-lock-fontify-block "scheme" 2 (point-max)))
      (setq result (buffer-substring 2 (point-max))))
    (let ((position 0))
      (while (< position (length result))
        (let ((next (next-property-change position result (length result))))
          (add-text-properties (+ begin position) (+ begin next)
                               (text-properties-at position result))
          (setq position next))))))

(defun probe-with-prototype (run &optional reuse-staging reuse-contexts)
  (let ((probe-use-context-cache reuse-contexts))
    (advice-add 'org-texmacs--font-lock-region :around #'probe-request)
    (when reuse-contexts
      (advice-add 'org-texmacs--font-lock-contexts :around #'probe-reuse-contexts))
    (unwind-protect
        (if reuse-staging
            (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme)
                       #'probe-stage-once))
              (funcall run))
          (funcall run))
      (advice-remove 'org-texmacs--font-lock-contexts #'probe-reuse-contexts)
      (advice-remove 'org-texmacs--font-lock-region #'probe-request))))

(defun probe-count-advice (name)
  (lambda (original &rest args)
    (cl-incf (gethash name probe-counts 0))
    (when (eq name 'contexts) (push args probe-context-ranges))
    (let ((result (apply original args)))
      (when (eq name 'region) (setq probe-bounds result))
      result)))

(defun probe-count (run)
  (let ((probe-counts (make-hash-table :test 'eq))
        probe-context-ranges probe-bounds
        (targets '((region . org-texmacs--font-lock-region)
                   (extend . org-texmacs--font-lock-extend)
                   (contexts . org-texmacs--font-lock-contexts)
                   (memo-miss . probe-walk-contexts)
                   (element . org-element-at-point)
                   (paragraph . org-texmacs--font-lock-paragraph-spans)
                   (ast . org-texmacs--call-with-ast-context)
                   (scheme . org-texmacs--font-lock-scheme)
                   (org-mode . org-mode)
                   (org-src . org-src-font-lock-fontify-block)))
        advices)
    (unwind-protect
        (progn
          (dolist (target targets)
            (let ((advice (probe-count-advice (car target))))
              (advice-add (cdr target) :around advice)
              (push (cons (cdr target) advice) advices)))
          (funcall run)
          (princ (format "  calls=%S bounds=%S context-ranges=%S\n"
                         (mapcar (lambda (target)
                                   (cons (car target) (gethash (car target) probe-counts 0)))
                                 targets)
                         probe-bounds (nreverse probe-context-ranges))))
      (dolist (entry advices) (advice-remove (car entry) (cdr entry))))))

(defun probe-edit (position)
  (let* ((old (char-after position))
         (new (if (eq old ?A) ?B ?A))
         (start (float-time)))
    (subst-char-in-region position (1+ position) old new)
    (let ((edited (float-time)))
      (jit-lock-fontify-now position (1+ position))
      (list (* 1000 (- edited start)) (* 1000 (- (float-time) edited))))))

(defun probe-percentile (values percentile)
  (nth (1- (ceiling (* percentile (length values)))) (sort values #'<)))

