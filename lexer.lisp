;;;; lexer.lisp
;;;;
;;;; Linguaggi di Programmazione - Anno Accademico 2025-2026
;;;; Progetto giugno 2026 (E3P) - "Lexer"
;;;;
;;;; Componenti del gruppo (uno per riga: Matricola Cognome Nome):
;;;;   886312 Ottone Jacopo

(eval-when (:compile-toplevel :load-toplevel :execute)
  (handler-case (require "cl-ppcre")
    (error () 
      (unless (find-package "CL-PPCRE")
        (error "Libreria CL-PPCRE non disponibile nel sistema.")))))

(defpackage :lexer
  (:use :common-lisp)
  (:export :make-lexer
           :tokenize
           :tokenize-file
           :default-rules
           :lex
           :rule))

(in-package :lexer)

(defun rule (pattern action)
  "Genera una cella cons che associa un pattern regex a una funzione di elaborazione."
  (cons pattern action))

(defstruct (lexer (:constructor %make-lexer (compiled-rules)))
  compiled-rules)

(defun make-lexer (rules)
  "Compila preventivamente ogni espressione regolare in uno scanner CL-PPCRE ottimizzato."
  (%make-lexer
   (mapcar (lambda (r)
             (cons (cl-ppcre:create-scanner (car r))
                   (cdr r)))
           rules)))

(defparameter *reserved-keywords*
  '("if" "then" "else" "while" "def" "for" "and" "or" "not" "return"))

(defun lexical-error (string pos)
  "Gestore standard delle eccezioni lessicali in caso di caratteri non validi."
  (error "Errore lessicale riscontrato alla posizione ~D, nei pressi di ~S"
         pos
         (subseq string pos (min (length string) (+ pos 20)))))

(defun process-id (matched)
  "Controlla se il lessema corrisponde a una keyword di sistema o a un id libero."
  (if (member matched *reserved-keywords* :test #'string=)
      (intern (string-upcase matched) :keyword)
      (list :id matched)))

(defun process-numeric (matched)
  "Esegue il parsing sicuro della stringa per istanziare un valore numerico reale o intero."
  (list :number (read-from-string matched)))

(defun process-string (matched)
  "Cattura il letterale stringa isolando il contenuto interno dalle virgolette esterne."
  (let ((len (length matched)))
    (list :string (subseq matched 1 (- len 1)))))

(defun generate-constant-token (token-sym)
  "Fabbrica di funzioni di ordine superiore per produrre token costanti (operatori)."
  (lambda (matched)
    (declare (ignore matched))
    token-sym))

(defun default-rules ()
  "Fornisce l'insieme ordinato di regole lessicali conformi alle specifiche estese."
  (list
   ;; Spazi e Commenti (vengono saltati tramite :skip)
   (rule "\\s+"                     (generate-constant-token :skip))
   (rule "%[^\\n]*"                 (generate-constant-token :skip))
   
   ;; Stringhe e Costanti Letterali
   (rule "\"[^\"]*\""               #'process-string)
   
   ;; Numeri (Inclusa la notazione scientifica opzionale con esponente eE)
   (rule "[0-9]+(\\.[0-9]+([eE][-+]?[0-9]+)?)?" #'process-numeric)
   
   ;; Identificatori e parole riservate
   (rule "[a-zA-Z_][a-zA-Z_0-9]*"   #'process-id)
   
   ;; Operatori Relazionali e di Assegnamento (Ordinati dal piu' lungo al piu' corto)
   (rule "=="                       (generate-constant-token :eq))
   (rule "!="                       (generate-constant-token :neq))
   (rule "<="                       (generate-constant-token :leq))
   (rule ">="                       (generate-constant-token :geq))
   (rule "="                        (generate-constant-token :assign))
   (rule "<"                        (generate-constant-token :lt))
   (rule ">"                        (generate-constant-token :gt))
   
   ;; Operatori Aritmetici Nativi
   (rule "\\+"                      (generate-constant-token :plus))
   (rule "-"                        (generate-constant-token :minus))
   (rule "\\*"                      (generate-constant-token :star))
   (rule "/"                        (generate-constant-token :slash))
   
   ;; Punteggiatura e Segni di Delimitazione Strutturale
   (rule "\\("                      (generate-constant-token :lparen))
   (rule "\\)"                      (generate-constant-token :rparen))
   (rule ","                        (generate-constant-token :comma))
   (rule ";"                        (generate-constant-token :semicolon))))

(defun find-longest-match (compiled-rules input pos)
  "Applica la politica del Maximal Munch per rintracciare il match valido piu' lungo partendo da pos."
  (let ((best-length -1)
        (best-lexeme nil)
        (best-action nil))
    (dolist (entry compiled-rules)
      (let ((scanner (car entry))
            (action  (cdr entry)))
        (multiple-value-bind (start end)
            (cl-ppcre:scan scanner input :start pos)
          (when (and start (= start pos))
            (let ((match-len (- end start)))
              (when (> match-len best-length)
                (setf best-length match-len
                      best-lexeme (subseq input pos end)
                      best-action action)))))))
    (values best-lexeme best-action)))

(defun tokenize (lexer input)
  "Esegue la scansione posizionale imperativa accumulando i token estratti in tempo O(1)."
  (do ((pos 0)
       (tokens '()))
      ((>= pos (length input)) (nreverse tokens))
    (multiple-value-bind (lexeme action)
        (find-longest-match (lexer-compiled-rules lexer) input pos)
      (if lexeme
          (let ((token (funcall action lexeme)))
            (setf pos (+ pos (length lexeme)))
            (unless (eq token :skip)
              (push token tokens)))
          (lexical-error input pos)))))

(defun read-file-into-string (path)
  "Utility per caricare il contenuto di un file sorgente in una stringa di testo."
  (with-open-file (stream path :direction :input :element-type 'character)
    (let* ((buf (make-string (file-length stream)))
           (n (read-sequence buf stream)))
      (subseq buf 0 n))))

(defun tokenize-file (lexer path)
  "Interfaccia per eseguire la tokenizzazione direttamente da file esterno."
  (tokenize lexer (read-file-into-string path)))

(defun lex (input)
  "Funzione di convenienza ad alto livello per lanciare il lexer predefinito su stringa."
  (tokenize (make-lexer (default-rules)) input))