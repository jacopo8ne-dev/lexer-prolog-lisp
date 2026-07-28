# Analizzatore Lessicale (Lexer) in Prolog e Lisp

Implementazione di un analizzatore lessicale (*lexer*) in due paradigmi di
programmazione dichiarativa — **logico** (SWI-Prolog) e **funzionale**
(Common Lisp) — sviluppata per il corso di Linguaggi di Programmazione presso
l'Università degli Studi di Milano-Bicocca (A.A. 2025-2026).

Lo stesso analizzatore è realizzato in entrambi i linguaggi con un'architettura
speculare, per confrontare come i due modelli computazionali affrontano il
medesimo problema: trasformare un flusso di caratteri in ingresso in una
sequenza di **token** classificati.

---

## Cosa fa

Il lexer riceve una stringa (o un file) e restituisce la lista dei token
riconosciuti. Categorie gestite:

- **Identificatori** — es. `x`, `contatore`, `_temp`
- **Parole chiave riservate** — `if`, `then`, `else`, `while`, `for`, `def`, `return`, `and`, `or`, `not`
- **Numeri** interi e reali, inclusa la notazione scientifica — es. `42`, `3.14`, `1.5e-3`
- **Stringhe letterali** racchiuse tra virgolette — es. `"testo"`
- **Operatori** relazionali, di assegnamento e aritmetici — `==` `!=` `<=` `>=` `=` `<` `>` `+` `-` `*` `/`
- **Delimitatori e punteggiatura** — `(` `)` `,` `;`
- **Spazi e commenti** (introdotti da `%`) vengono riconosciuti e scartati

---

## Struttura del repository

```
.
├── prolog/
│   └── lexer.pl        # Implementazione in SWI-Prolog (usa library(pcre))
├── lisp/
│   └── lexer.lisp      # Implementazione in Common Lisp (usa cl-ppcre)
└── README.md
```

---

## Scelte progettuali

**Architettura table-driven.** Le regole lessicali non sono cablate nel motore:
sono una lista di coppie `(pattern, azione)`, dove l'azione è una funzione che
trasforma il lessema riconosciuto nel token corrispondente. Questo rende il
lexer estensibile — è possibile costruirne uno con regole personalizzate tramite
`make_lexer` / `make-lexer` senza toccare il motore di scansione.

**Maximal munch (match più lungo).** A ogni posizione il motore considera tutte
le regole che combaciano e sceglie quella che consuma più caratteri. In caso di
parità di lunghezza, vince la regola dichiarata per prima: è ciò che permette,
per esempio, di riconoscere `>=` come un unico token invece che come `>` seguito
da `=`.

**Regex tramite librerie mature.** In Prolog si usa `library(pcre)` (il binding
PCRE ufficiale di SWI-Prolog), preferito a pacchetti esterni non ufficiali per
stabilità e portabilità. In Lisp si usa `cl-ppcre`, con gli scanner
**pre-compilati** una sola volta in fase di costruzione del lexer per efficienza.

**Gestione degli errori.** In presenza di un carattere non riconoscibile, il
lexer solleva un errore che riporta la posizione esatta e un frammento di
contesto, invece di fallire silenziosamente.

---

## Come eseguirlo

### Versione Prolog (SWI-Prolog)

```prolog
?- [prolog/lexer].
?- lex("x = 3 + 4 * 2", Tokens).
Tokens = [id("x"), assign, number(3), plus, number(4), star, number(2)].
```

Esempio con parola chiave:

```prolog
?- lex("if x then", Tokens).
Tokens = [if, id("x"), then].
```

Tokenizzazione diretta da file:

```prolog
?- default_rules(R), make_lexer(R, L), tokenize_file(L, "esempi/test.txt", Tokens).
```

### Versione Lisp (Common Lisp, es. SBCL)

```lisp
(load "lisp/lexer.lisp")
(lexer:lex "x = 3 + 4 * 2")
;; => ((:ID "x") :ASSIGN (:NUMBER 3) :PLUS (:NUMBER 4) :STAR (:NUMBER 2))

(lexer:lex "if x then")
;; => (:IF (:ID "x") :THEN)
```

> Richiede la libreria `cl-ppcre` (installabile via Quicklisp: `(ql:quickload "cl-ppcre")`).

---

## Confronto tra i due approcci

Lo stesso progetto in due paradigmi mette in luce differenze interessanti:

- **Selezione del match.** In Prolog è naturale raccogliere *tutti* i candidati
  con `findall` e poi ordinarli con `predsort`, sfruttando il backtracking e
  l'unificazione. In Lisp l'approccio è imperativo: un ciclo `dolist` che tiene
  traccia del match migliore incontrato finora.
- **Rappresentazione dei token.** Prolog usa termini composti (`id("x")`,
  `number(3)`); Lisp usa liste e keyword symbol (`(:id "x")`, `:assign`),
  sfruttando l'omoiconicità del linguaggio.
- **Scansione.** La versione Prolog àncora la regex alla posizione corrente con
  `re_matchsub(..., [anchored(true), start(Position)])`; la versione Lisp
  pre-compila gli scanner e riparte da `:start pos` a ogni iterazione.

---

## Cosa ho imparato

- La differenza pratica tra risolvere un problema in modo **dichiarativo/logico**
  (descrivere *cosa* deve valere e lasciare che il motore cerchi) e in modo
  **funzionale con stato esplicito** (descrivere *come* accumulare il risultato).
- L'uso di regex compilate e della strategia maximal munch, alla base di ogni
  analizzatore lessicale reale.
- Il valore di un'architettura data-driven per rendere estensibile un componente.

---

*Progetto individuale — Matricola 886312, Ottone Jacopo.*
*Corso di Laurea in Informatica, Università degli Studi di Milano-Bicocca.*
