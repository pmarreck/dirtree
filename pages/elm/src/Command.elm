module Command exposing (argv, quote)


type Quote
    = Bare
    | Single
    | Double
    | Escape Quote



-- @big_o {"function":"Command.argv","id":"demo_command","n":"line characters","work":"character visits","model":"O(n)"}


argv : String -> Result String (List String)
argv line =
    if String.length line > 256 || String.any unsafe line then
        Err "Use one line of at most 256 characters."

    else
        words (String.toList line) Bare False [] []
            |> Result.map
                (\tokens ->
                    case tokens of
                        "dirtree" :: rest ->
                            rest

                        _ ->
                            tokens
                )
            |> Result.andThen validate


unsafe : Char -> Bool
unsafe c =
    Char.toCode c < 32 || (Char.toCode c >= 127 && Char.toCode c < 160) || c == '\u{2028}' || c == '\u{2029}'



-- Limit the demo to its four levels, including when using assignment syntax.


validate : List String -> Result String (List String)
validate args =
    case args of
        verb :: _ :: note :: [] ->
            if List.member verb [ "annotate", "note" ] then
                if String.length note > 120 then
                    Err "Use a note of at most 120 characters."

                else
                    Ok args

            else
                checkDepth args False |> Result.map (always args)

        _ ->
            checkDepth args False |> Result.map (always args)


checkDepth : List String -> Bool -> Result String ()
checkDepth args seen =
    case args of
        [] ->
            Ok ()

        "--" :: _ ->
            Ok ()

        flag :: rest ->
            if String.startsWith "--depth=" flag || String.startsWith "depth=" flag then
                depthValue (String.split "=" flag |> List.drop 1 |> String.join "=") rest seen

            else if List.member flag [ "depth", "--depth", "-d" ] then
                case rest of
                    d :: more ->
                        depthValue d more seen

                    [] ->
                        Ok ()

            else
                checkDepth rest seen


depthValue : String -> List String -> Bool -> Result String ()
depthValue value rest seen =
    if seen || not (List.member value [ "1", "2", "3", "4" ]) then
        Err "Choose one depth from 1 to 4."

    else
        checkDepth rest True



-- @big_o {"function":"Command.words","id":"split_command","n":"line characters","work":"characters consumed","model":"O(n)"}


words : List Char -> Quote -> Bool -> List Char -> List String -> Result String (List String)
words chars mode started token acc =
    case ( chars, mode ) of
        ( [], Bare ) ->
            if started then
                Ok (List.reverse (String.fromList (List.reverse token) :: acc))

            else
                Ok (List.reverse acc)

        ( [], _ ) ->
            Err "Finish the quote or escape."

        ( c :: rest, Escape prev ) ->
            words rest prev True (c :: token) acc

        ( '\'' :: rest, Single ) ->
            words rest Bare True token acc

        ( '"' :: rest, Double ) ->
            words rest Bare True token acc

        ( '\'' :: rest, Bare ) ->
            words rest Single True token acc

        ( '"' :: rest, Bare ) ->
            words rest Double True token acc

        ( '\\' :: rest, Bare ) ->
            words rest (Escape Bare) True token acc

        ( '\\' :: rest, Double ) ->
            words rest (Escape Double) True token acc

        ( ' ' :: rest, Bare ) ->
            if started then
                words rest Bare False [] (String.fromList (List.reverse token) :: acc)

            else
                words rest Bare False [] acc

        ( c :: rest, _ ) ->
            words rest mode True (c :: token) acc



-- @big_o {"function":"Command.quote","id":"copy_word","n":"word characters","work":"characters copied","model":"O(n)"}


quote : String -> String
quote s =
    if s /= "" && String.all (\c -> Char.isAlphaNum c || String.contains (String.fromChar c) "-_./=") s then
        s

    else
        "'" ++ String.replace "'" "'\\''" s ++ "'"
