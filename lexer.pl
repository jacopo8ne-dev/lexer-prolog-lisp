%%%% Linguaggi di Programmazione - Anno Accademico 2025-2026
%%%% Progetto giugno 2026 (E3P) - "Lexer"
%%%%
%%%% Componenti del gruppo:
%%%%   886312 Ottone Jacopo

:- module(lexer,
          [ make_lexer/2,        % make_lexer(+Rules, -Lexer)
            tokenize/3,          % tokenize(+Lexer, +Input, -Tokens)
            tokenize_file/3,     % tokenize_file(+Lexer, +File, -Tokens)
            default_rules/1,     % default_rules(-Rules)
            lex/2                % lex(+Input, -Tokens)
          ]).

:- use_module(library(pcre)).
:- use_module(library(readutil)).

%%% DIZIONARIO DELLE REGOLE PREDEFINITE

default_rules([
    % Elementi strutturali e whitespace scartati tramite il token 'skip'
    rule("\\s+",                     process_constant(skip)),
    rule("%[^\\n]*",                 process_constant(skip)),
    
    % Costanti letterali e stringhe racchiuse tra virgolette
    rule("\"[^\"]*\"",               process_string_literal),
    
    % Numeri interi e reali stabili (comprensivi di notazione scientifica opzionale)
    rule("[0-9]+(\\.[0-9]+([eE][-+]?[0-9]+)?)?", process_numeric_literal),
    
    % Identificatori di variabili e controllo parole chiave riservate
    rule("[a-zA-Z_][a-zA-Z_0-9]*",   process_identifier),
    
    % Operatori di confronto e assegnamento (ordinamento maximal munch nativo)
    rule("==",                       process_constant(eq)),
    rule("!=",                       process_constant(neq)),
    rule("<=",                       process_constant(leq)),
    rule(">=",                       process_constant(geq)),
    rule("=",                        process_constant(assign)),
    rule("<",                        process_constant(less)),
    rule(">",                        process_constant(greater)),
    
    % Operatori aritmetici standard
    rule("\\+",                      process_constant(plus)),
    rule("-",                        process_constant(minus)),
    rule("\\*",                      process_constant(star)),
    rule("/",                        process_constant(slash)),
    
    % Delimitatori e punteggiatura sintattica
    rule("\\(",                      process_constant(lparen)),
    rule("\\)",                      process_constant(rparen)),
    rule(",",                        process_constant(comma)),
    rule(";",                        process_constant(semicolon))
]).

%%% INTERFACCIA E COSTRUZIONE DEL LEXER

make_lexer(Rules, custom_lexer(Rules)) :-
    is_list(Rules),
    verify_lexical_rules(Rules).

verify_lexical_rules([]).
verify_lexical_rules([rule(Pattern, _Action) | Rest]) :-
    !,
    ( catch(re_compile(Pattern, _, []), _, fail)
    -> verify_lexical_rules(Rest)
    ;  throw(error(bad_regex_pattern(Pattern), context(make_lexer/2, _)))
    ).
verify_lexical_rules([Malformed | _]) :-
    throw(error(malformed_rule_definition(Malformed), context(make_lexer/2, _))).

tokenize(custom_lexer(Rules), Input, Tokens) :-
    to_string(Input, CleanString),
    execute_scanning(Rules, CleanString, 0, Tokens).

tokenize_file(Lexer, FilePath, Tokens) :-
    read_file_to_string(FilePath, TextContent, []),
    tokenize(Lexer, TextContent, Tokens).

lex(Input, Tokens) :-
    default_rules(Rules),
    make_lexer(Rules, Lexer),
    tokenize(Lexer, Input, Tokens).

%%% MOTORE DI SCANSIONE RICORSIVO E SELEZIONE DEL MATCH (Maximal Munch)

execute_scanning(Rules, String, Position, Tokens) :-
    string_length(String, StringLength),
    ( Position >= StringLength
    -> Tokens = []
    ;  ( find_optimal_match(Rules, String, Position, MatchLength, CurrentToken)
       -> NextPosition is Position + MatchLength,
          ( CurrentToken == skip
          -> Tokens = RemainingTokens
          ;  Tokens = [CurrentToken | RemainingTokens]
          ),
          execute_scanning(Rules, String, NextPosition, RemainingTokens)
       ;  raise_lexical_fault(String, Position)
       )
    ).

find_optimal_match(Rules, String, Position, BestLength, BestToken) :-
    findall(candidate(Len, Index, Action, Text),
            ( nth0(Index, Rules, rule(Pattern, Action)),
              re_matchsub(Pattern, String, Context,
                          [anchored(true), start(Position), capture_type(string)]),
              get_dict(0, Context, Text),
              string_length(Text, Len),
              Len > 0
            ),
            CandidatesList),
    CandidatesList \== [],
    predsort(compare_candidates, CandidatesList, [candidate(BestLength, _, WinningAction, WinningText) | _]),
    call(WinningAction, WinningText, BestToken).

compare_candidates(Result, candidate(L1, I1, _, _), candidate(L2, I2, _, _)) :-
    ( L1 > L2  -> Result = (<)
    ; L1 < L2  -> Result = (>)
    ; I1 =< I2 -> Result = (<)
    ;             Result = (>)
    ).

raise_lexical_fault(String, Position) :-
    string_length(String, TotalLength),
    Size is min(20, TotalLength - Position),
    sub_string(String, Position, Size, _, ContextSnippet),
    throw(error(lexical_failure_at_position(Position, ContextSnippet), context(tokenize/3, _))).

%%% FUNZIONI DI TRASFORMAZIONE DEI LETTERALI (Actions)

process_constant(Token, _MatchedText, Token).

process_identifier(MatchedText, Token) :-
    ( is_reserved_keyword(MatchedText)
    -> atom_string(Token, MatchedText)
    ;  Token = id(MatchedText)
    ).

process_numeric_literal(MatchedText, number(Value)) :-
    number_string(Value, MatchedText).

process_string_literal(MatchedText, string(Content)) :-
    string_length(MatchedText, CompleteLength),
    InnerSize is CompleteLength - 2,
    sub_string(MatchedText, 1, InnerSize, 1, Content).

%%% UTILITY E STRUTTURE DATI DI SUPPORTO

to_string(TargetString, TargetString) :- string(TargetString), !.
to_string(AtomInput, TargetString) :- atom(AtomInput), !, atom_string(AtomInput, TargetString).
to_string(CodeList, TargetString) :-
    is_list(CodeList),
    !,
    ( maplist(integer, CodeList)
    -> string_codes(TargetString, CodeList)
    ;  string_chars(TargetString, CodeList)
    ).

is_reserved_keyword("if").
is_reserved_keyword("then").
is_reserved_keyword("else").
is_reserved_keyword("while").
is_reserved_keyword("for").
is_reserved_keyword("def").
is_reserved_keyword("return").
is_reserved_keyword("and").
is_reserved_keyword("or").
is_reserved_keyword("not").