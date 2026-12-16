;;; probe.el --- Isolated direct Scheme presentation backend -*- lexical-binding: t; -*-

(defvar probe-scheme-buffer nil)
(defvar probe-fallback-count 0)

(defun probe-direct-request (original &rest args)
  (let (probe-scheme-buffer)
    (unwind-protect (apply original args)
      (when probe-scheme-buffer (kill-buffer probe-scheme-buffer)))))

(defun probe-initialize-scheme (mode)
  (funcall mode))

(defun probe-scheme-runs (source mode)
  (unless probe-scheme-buffer
    (setq probe-scheme-buffer (generate-new-buffer " *STM probe Scheme view*")))
  (with-current-buffer probe-scheme-buffer
    (erase-buffer)
    (insert source " ")
    (unless (eq major-mode mode) (probe-initialize-scheme mode))
    (font-lock-ensure)
    (let* ((position (point-min))
           (end (+ position (length source)))
           (managed (append '(face font-lock-face syntax-table) font-lock-extra-managed-props))
           (default-syntax (syntax-table))
           runs)
      (while (< position end)
        (let ((next (next-property-change position nil end))
              properties)
          (dolist (property managed)
            (let ((value (or (get-text-property position property)
                             (and (eq property 'syntax-table) default-syntax))))
              (when value
                (when (eq property 'invisible) (throw 'probe-staging-required nil))
                (setq properties (cons property (cons value properties))))))
          (push (list (1- position) (1- next) properties) runs)
          (setq position next)))
      (nreverse runs))))

(defun probe-direct-scheme (begin end)
  (let* ((source (buffer-substring-no-properties begin end))
         (mode (org-src-get-lang-mode-if-bound "scheme"))
         (runs (and mode (not (string-search "\t" source))
                    (catch 'probe-staging-required
                      (condition-case nil (probe-scheme-runs source mode)
                        (error nil))))))
    ;; Conservative compatibility path for tabs, invisible text and mode errors.
    (if (and mode (null runs))
        (progn (cl-incf probe-fallback-count) (probe-stage-once begin end))
      (remove-text-properties begin end '(face nil))
      (dolist (run runs)
        (add-text-properties (+ begin (nth 0 run)) (+ begin (nth 1 run)) (nth 2 run)))
      (let ((face (nth 1 (assoc-string "scheme" org-src-block-faces t))))
        (when (or (facep face) (listp face))
          (font-lock-append-text-property begin end 'face face)))
      (font-lock-append-text-property begin end 'face 'org-block)
      (add-text-properties begin end '(font-lock-fontified t fontified t font-lock-multiline t)))))

(defun probe-with-backend (backend run)
  (probe-with-matcher
   'both
   (lambda ()
     (if (eq backend 'direct)
         (progn
           (advice-add 'probe-keyword-pass :around #'probe-direct-request)
           (unwind-protect
               (cl-letf (((symbol-function 'org-texmacs--font-lock-scheme) #'probe-direct-scheme))
                 (funcall run))
             (advice-remove 'probe-keyword-pass #'probe-direct-request)))
       (funcall run)))))

(defun probe-backend-counts (backend)
  (let* ((probe-fallback-count 0) (inits 0) (calls 0) results
         (count-init (lambda (&rest _) (cl-incf inits)))
         (count-scheme (lambda (&rest _) (cl-incf calls))))
    (advice-add 'probe-initialize-scheme :before count-init)
    (advice-add 'org-texmacs--font-lock-scheme :before count-scheme)
    (unwind-protect
        (probe-with-fixture
         10 backend
         (lambda ()
           (font-lock-ensure)
           (dolist (entry probe-cases)
             (let ((position (probe-position (cadr entry) 10))
                   (original font-lock-fontify-region-function)
                   bounds (probe-fallback-count 0))
               (setq calls 0 inits 0)
               (let ((font-lock-fontify-region-function
                      (lambda (&rest args)
                        (let ((result (apply original args)))
                          (push result bounds)
                          result))))
                 (probe-edit position))
               (push (list (car entry) (nreverse bounds) calls inits probe-fallback-count) results)))))
      (advice-remove 'org-texmacs--font-lock-scheme count-scheme)
      (advice-remove 'probe-initialize-scheme count-init))
    (nreverse results)))

(defun probe-microbatch (backend count)
  (with-temp-buffer
    (delay-mode-hooks (org-mode))
    (let ((payload "(concat (rsub \"badge\") (frac \"amber\" (concat \"rack\" (rsub \"blue\"))))")
          (render (if (eq backend 'direct) #'probe-direct-scheme #'probe-stage-once))
          spans times)
      (dotimes (_ count)
        (insert "\n")
        (let ((begin (point)))
          (insert payload)
          (push (cons begin (point)) spans)))
      (cl-labels ((batch ()
                    (let (probe-staging probe-scheme-buffer)
                      (unwind-protect
                          (with-silent-modifications
                            (dolist (span spans)
                              (org-unfontify-region (car span) (cdr span))
                              (funcall render (car span) (cdr span))))
                        (when probe-staging (kill-buffer probe-staging))
                        (when probe-scheme-buffer (kill-buffer probe-scheme-buffer))))))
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
(princ "40 samples after 5 warmups; median/p95; separate call-count pass\n")
(let ((baseline (probe-with-backend 'org-src (lambda () (probe-semantic-snapshot 'org-src)))))
  (probe-with-backend 'direct
    (lambda ()
      (probe-run-check 'complex-property-parity
                       (lambda () (cl-assert (equal baseline (probe-semantic-snapshot 'direct))))))))
(dolist (backend '(org-src direct))
  (dolist (count '(1 28)) (probe-microbatch backend count))
  (probe-with-backend backend (lambda () (probe-local 10 backend probe-cases))))
;; Trace source range and Scheme dispatch without wrapping the timed operations.
(let* ((baseline (probe-with-backend 'org-src (lambda () (probe-backend-counts 'org-src))))
       (direct (probe-with-backend 'direct (lambda () (probe-backend-counts 'direct)))))
  (princ "Refresh fields: edit kind, JIT bounds, rendered spans, direct Scheme initializations, fallbacks\n")
  (princ (format "refresh/org-src=%S\nrefresh/direct=%S\n" baseline direct))
  (probe-run-check
   'complex-refresh-same-bounds-and-no-direct-fallback
   (lambda ()
     (cl-assert (equal (mapcar (lambda (row) (cl-subseq row 0 3)) baseline)
                       (mapcar (lambda (row) (cl-subseq row 0 3)) direct)))
     (cl-assert (cl-every (lambda (row) (= 28 (nth 2 row))) baseline))
     (cl-assert (cl-every (lambda (row) (and (= 1 (nth 3 row)) (zerop (nth 4 row)))) direct)))))
(probe-with-backend 'direct
  (lambda ()
    (probe-run-check 'inline-lifecycle #'probe-inline-lifecycle)
    (probe-run-check 'native-and-expansion #'probe-native-expansion)
    (let* ((selector '(and "^org-texmacs-\\(font-lock-\\|edit-mode-org-src-dispatch$\\)"
                           (not "^org-texmacs-font-lock-\\(existing-buffer-fresh-load\\|jit-region-extension\\)$")))
           (stats (ert-run-tests-batch selector)))
      (cl-incf probe-errors (ert-stats-completed-unexpected stats))
      (princ (format "retained-in-process-ert unexpected=%d\n" (ert-stats-completed-unexpected stats))))))
(cl-assert (zerop probe-errors))
