;;; probe.el --- Complex-case fontification probe -*- lexical-binding: t; -*-

(defconst probe-cases
  '((prose "Copy the label card")
    (mixed "The panel lists")
    (equation "\"pulse\"")))

(defun probe-no-worker (&rest _)
  (error "Fontification called the native worker"))

(defun probe-fixture (count)
  (with-temp-buffer
    (insert-file-contents (getenv "PROBE_FIXTURE"))
    (goto-char (point-min))
    (dotimes (_ count) (cl-assert (re-search-forward "^\\*\\* " nil t)))
    (let ((end (if (re-search-forward "^\\*\\* " nil t)
                   (match-beginning 0)
                 (point-max))))
      (buffer-substring-no-properties (point-min) end))))

(defun probe-with-fixture (count variant run)
  (with-temp-buffer
    (rename-buffer (generate-new-buffer-name "issue-18 complex benchmark"))
    (org-mode)
    (setq-local org-texmacs--font-lock-enabled (not (eq variant 'off)))
    (setq-local org-src-fontify-natively t)
    (setq-local org-highlight-latex-and-related nil)
    (org-compute-latex-and-related-regexp)
    (insert (probe-fixture count))
    (buffer-enable-undo)
    (let ((noninteractive nil)) (font-lock-mode 1))
    (cl-assert jit-lock-mode)
    (funcall run)))

(defun probe-position (anchor count)
  ;; Use the middle subtree in each scale, never either buffer edge.
  (goto-char (point-min))
  (dotimes (_ (1+ (/ count 2))) (re-search-forward "^\\*\\* " nil nil))
  (search-forward anchor)
  (+ (match-beginning 0) (if (eq (aref anchor 0) ?\") 1 0)))

(defun probe-verify-owners (count)
  (dolist (entry '(("\\((math " . 17) ("#+begin_equation*\n" . 11)))
    (goto-char (point-min))
    (let ((seen 0))
      (while (search-forward (car entry) nil t)
        (cl-assert (get-text-property (point) 'org-texmacs--font-lock-owner))
        (cl-assert (get-text-property (point) 'syntax-table))
        (cl-incf seen))
      (cl-assert (= seen (* count (cdr entry)))))))

(defun probe-presentation ()
  (let (snapshot)
    (dotimes (offset (buffer-size))
      (let ((position (1+ offset)))
        (push (mapcar (lambda (property)
                        (get-text-property position property))
                      '(face syntax-table invisible org-src-invisible display
                             fontified font-lock-multiline org-texmacs--font-lock-owner))
              snapshot)))
    snapshot))

(defun probe-semantic-snapshot (variant)
  (probe-with-fixture
   5 variant
   (lambda ()
     (let ((tick (buffer-chars-modified-tick))
           (text (buffer-substring-no-properties (point-min) (point-max))))
       (font-lock-ensure)
       (cl-assert (= tick (buffer-chars-modified-tick)))
       (cl-assert (equal text (buffer-substring-no-properties (point-min) (point-max))))
       (probe-verify-owners 5)
       (let ((initial (probe-presentation)))
         (dolist (entry probe-cases)
           (probe-edit (probe-position (cadr entry) 5)))
         (probe-verify-owners 5)
         (list initial (probe-presentation)))))))

(defun probe-full (count variant)
  (let (times)
    (dotimes (_ 4)
      (probe-with-fixture
       count variant
       (lambda ()
         (garbage-collect)
         (let ((start (float-time)))
           (font-lock-ensure)
           (push (* 1000 (- (float-time) start)) times)))))
    (princ (format "full/%s trees=%d samples-ms=%S\n" variant count (nreverse times)))))

(defun probe-local (count variant cases)
  (probe-with-fixture
   count variant
   (lambda ()
     (font-lock-ensure)
     (dolist (entry cases)
       (let ((position (probe-position (cadr entry) count))
             edit jit)
         (dotimes (_ 5) (probe-edit position))
         (garbage-collect)
         (let ((gcs gcs-done))
           (dotimes (_ 40)
             (pcase-let ((`(,change ,refresh) (probe-edit position)))
               (push change edit)
               (push refresh jit)))
           (princ (format "%s/%s trees=%d edit-ms=%.3f/%.3f jit-ms=%.3f/%.3f GC=%d\n"
                          (car entry) variant count
                          (probe-percentile edit .5) (probe-percentile edit .95)
                          (probe-percentile jit .5) (probe-percentile jit .95)
                          (- gcs-done gcs))))
         (probe-count (lambda () (probe-edit position))))))))

(defun probe-trace-extensions (variant)
  (probe-with-fixture
   10 variant
   (lambda ()
     (font-lock-ensure)
     (let* ((position (probe-position "Copy the label card" 10))
            (font-lock-extend-region-functions
             (mapcar
              (lambda (original)
                (lambda ()
                  (let* ((before (cons font-lock-beg font-lock-end))
                         (changed (funcall original))
                         (after (cons font-lock-beg font-lock-end)))
                    (unless (equal before after)
                      (princ (format "extend/%s %S %S -> %S\n"
                                     variant original before after)))
                    changed)))
              font-lock-extend-region-functions)))
       (probe-count (lambda () (probe-edit position)))))))

(princ (format "Emacs=%s Org=%s\n" emacs-version (org-version)))
(cl-assert (equal emacs-version "31.1"))
(cl-assert (equal (org-version) "9.8.10"))
(cl-assert (file-in-directory-p (symbol-file 'org-texmacs--font-lock-region)
                                (getenv "PROBE_SOURCE")))
(princ "Local: 40 samples after 5 warmups; median/p95; separate call-count pass\n")
(advice-add 'org-texmacs--worker-request :before #'probe-no-worker)
(let ((baseline (probe-semantic-snapshot 'on)))
  (probe-with-prototype
   (lambda () (cl-assert (equal baseline (probe-semantic-snapshot 'reuse)))) t)
  (probe-with-prototype
   (lambda () (cl-assert (equal baseline (probe-semantic-snapshot 'memo)))) nil t))
(princ "5-tree property snapshots match baseline before/after edits for both variants; all expected owners/syntax present\n")
(dolist (count '(5 10))
  (probe-full count 'off)
  (probe-full count 'on)
  (probe-with-prototype (lambda () (probe-full count 'reuse)) t)
  (probe-local count 'off probe-cases)
  (probe-local count 'on probe-cases)
  (probe-with-prototype (lambda () (probe-local count 'reuse probe-cases)) t))
(probe-with-prototype (lambda () (probe-local 10 'memo probe-cases)) nil t)
(probe-trace-extensions 'off)
(probe-trace-extensions 'on)
