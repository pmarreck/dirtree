port module Main exposing (Model, Msg(..), Status, init, main, update)

import Browser
import Command
import Engine exposing (Frame, Outcome(..))
import Html exposing (Html, button, div, fieldset, form, h2, input, label, legend, p, pre, span, strong, text)
import Html.Attributes as A
import Html.Events as E
import Json.Decode as D
import Json.Encode as J


port request : J.Value -> Cmd msg


port response : (D.Value -> msg) -> Sub msg


type Status
    = Ready
    | Running (List String) Bool
    | Error Int String
    | Reference String
    | Unavailable String


type alias Model =
    { line : String
    , status : Status
    , id : Int
    , frame : Frame
    , original : Frame
    , example : String
    , base : String
    , saved : List String
    , last : List String
    , past : List String
    , future : List String
    , history : List String
    , copy : String
    , terminal : Bool
    }


type Msg
    = Edit String
    | Run
    | Reset
    | Result D.Value
    | ToggleHelp
    | Try
    | Copy
    | Preset String
    | Recall Bool


main : Program D.Value Model Msg
main =
    Browser.element { init = init, view = view, update = update, subscriptions = always (response Result) }


init : D.Value -> ( Model, Cmd Msg )
init flags =
    case D.decodeValue (D.map3 (\f e b -> ( f, e, b )) Engine.decode (D.field "example" D.string) (D.field "base" D.string)) flags of
        Ok ( frame, example, base ) ->
            ( start frame example base Ready, Cmd.none )

        Err issue ->
            ( start { stdout = "", ansi = "", stderr = "", saved = "", depth = 4, color = False, notes = True, folders = { git = "", build = "", assets = False } } "" "" (Unavailable (D.errorToString issue)), Cmd.none )


start : Frame -> String -> String -> Status -> Model
start frame example base status =
    { line = "", status = status, id = 0, frame = frame, original = frame, example = example, base = base, saved = [], last = [], past = [], future = [], history = [], copy = "Copy commands", terminal = False }



-- @big_o {"function":"Main.submit","id":"submit_cli","n":"bounded command and settings bytes","work":"port bytes","model":"O(n)"}


submit : Bool -> Model -> List String -> ( Model, Cmd Msg )
submit preset m args =
    let
        next : Int
        next =
            m.id + 1
    in
    ( { m | status = Running args preset, id = next, copy = "Copy commands" }
    , request (J.object [ ( "id", J.int next ), ( "kind", J.string "run" ), ( "args", J.list J.string args ), ( "saved", J.string m.frame.saved ) ])
    )


command : List String -> String
command args =
    String.join " " ("dirtree" :: List.map Command.quote args)


commands : Model -> String
commands m =
    let
        root : String
        root =
            if List.isEmpty m.last || List.member "." m.last then
                ""

            else
                " ."
    in
    String.join "\n" (m.example :: List.reverse m.saved ++ [ String.trimRight (m.base ++ root ++ " " ++ String.join " " (List.map Command.quote m.last)) ])


update : Msg -> Model -> ( Model, Cmd Msg )
update msg m =
    case msg of
        Edit line ->
            ( { m | line = line, past = m.history, future = [] }, Cmd.none )

        Recall up ->
            case ( up, m.past, m.future ) of
                ( True, entry :: rest, _ ) ->
                    ( { m | line = entry, past = rest, future = m.line :: m.future }, Cmd.none )

                ( False, _, entry :: rest ) ->
                    ( { m | line = entry, past = m.line :: m.past, future = rest }, Cmd.none )

                _ ->
                    ( m, Cmd.none )

        Run ->
            case Command.argv m.line of
                Err reason ->
                    ( { m | status = Error 2 reason }, Cmd.none )

                Ok args ->
                    let
                        history : List String
                        history =
                            List.take 30 (m.line :: m.history)
                    in
                    submit False { m | history = history, past = history, future = [] } args

        Reset ->
            let
                fresh : Model
                fresh =
                    start m.original m.example m.base Ready
            in
            ( { fresh | id = m.id + 1, terminal = m.terminal }, Cmd.none )

        ToggleHelp ->
            case m.status of
                Reference _ ->
                    ( { m | status = Ready }, Cmd.none )

                _ ->
                    submit False m [ "--help" ]

        Try ->
            ( { m | line = noteExample }, request (J.object [ ( "kind", J.string "select" ) ]) )

        Copy ->
            ( m, request (J.object [ ( "kind", J.string "copy" ), ( "id", J.int m.id ), ( "text", J.string (commands m) ) ]) )

        Preset flags ->
            let
                args : List String
                args =
                    String.words flags
            in
            submit True { m | line = command args } args

        Result value ->
            ( receive value m, Cmd.none )


receive : D.Value -> Model -> Model
receive value m =
    case D.decodeValue (D.field "kind" D.string) value of
        Ok "plain" ->
            { m | terminal = False }

        Ok "terminal" ->
            { m | terminal = True }

        Ok "unavailable" ->
            { m | status = Unavailable "WebAssembly unavailable. Showing the static example." }

        _ ->
            case D.decodeValue (D.field "id" D.int) value of
                Err issue ->
                    { m | status = Error 1 (D.errorToString issue) }

                Ok n ->
                    if n /= m.id then
                        m

                    else if D.decodeValue (D.field "kind" D.string) value == Ok "copied" then
                        { m | copy = "Copied!" }

                    else if D.decodeValue (D.field "kind" D.string) value == Ok "selected" then
                        { m | copy = "Selected for copying" }

                    else
                        case m.status of
                            Running args preset ->
                                case D.decodeValue Engine.reply value of
                                    Err issue ->
                                        { m | status = Error 1 (D.errorToString issue) }

                                    Ok (Failed code reason) ->
                                        { m | status = Error code reason }

                                    Ok (Help help) ->
                                        { m | status = Reference help, line = "" }

                                    Ok (View save frame) ->
                                        if save && List.length m.saved >= 100 then
                                            { m | status = Error 1 "100 saved commands. Reset to start over." }

                                        else
                                            { m
                                                | status = Ready
                                                , frame = frame
                                                , saved =
                                                    if save then
                                                        command args :: m.saved

                                                    else
                                                        m.saved
                                                , last =
                                                    if save then
                                                        []

                                                    else
                                                        args
                                                , line =
                                                    if preset then
                                                        m.line

                                                    else
                                                        ""
                                            }

                            _ ->
                                m


noteExample : String
noteExample =
    "dirtree note README.md 'The README'"


key : Html.Attribute Msg
key =
    E.preventDefaultOn "keydown"
        (D.field "key" D.string
            |> D.andThen
                (\k ->
                    case k of
                        "ArrowUp" ->
                            D.succeed ( Recall True, True )

                        "ArrowDown" ->
                            D.succeed ( Recall False, True )

                        _ ->
                            D.fail "Native edit"
                )
        )


view : Model -> Html Msg
view m =
    let
        disabled : Bool
        disabled =
            case m.status of
                Unavailable _ ->
                    True

                _ ->
                    False

        error : String
        error =
            case m.status of
                Error code reason ->
                    "Exit " ++ String.fromInt code ++ " · " ++ reason ++ " Previous tree retained."

                Unavailable reason ->
                    reason

                _ ->
                    ""

        help : Bool
        help =
            case m.status of
                Reference _ ->
                    True

                _ ->
                    False

        output : String
        output =
            case m.status of
                Reference body ->
                    body

                _ ->
                    m.frame.stdout

        action : String -> Msg -> String -> Html Msg
        action name msg title =
            button [ A.id name, A.type_ "button", E.onClick msg, A.disabled disabled ] [ text title ]
    in
    div [ A.id "workspace" ]
        [ div [ A.id "demo" ]
            [ div [ A.class "console" ]
                [ div [ A.class "bar" ]
                    [ strong [] [ text "~/orbit" ]
                    , action "help"
                        ToggleHelp
                        (if help then
                            "Back to tree"

                         else
                            "--help"
                        )
                    , span [ A.id "count", A.attribute "role" "status" ]
                        [ text
                            (if disabled then
                                "Example"

                             else if error /= "" then
                                "Previous view"

                             else
                                "Exit 0"
                            )
                        ]
                    ]
                , form [ A.id "prompt", E.onSubmit Run ]
                    [ label [ A.for "cmd" ] [ text "$" ], input [ A.id "cmd", A.maxlength 256, A.spellcheck False, A.autocomplete False, A.attribute "autocapitalize" "none", A.attribute "aria-label" "Dirtree command or options", A.attribute "aria-describedby" "hint", A.placeholder "dirtree", A.value m.line, E.onInput Edit, key, A.disabled disabled ] [], button [ A.disabled disabled ] [ text "Run" ] ]
                , p [ A.id "error", A.attribute "role" "alert" ] [ text error ]
                , div [ A.class "screen", A.tabindex 0, A.attribute "role" "region", A.attribute "aria-label" "Scrollable command output" ]
                    [ pre [ A.id "tree", A.attribute "aria-live" "polite", A.classList [ ( "sr-only", m.terminal && not help ), ( "help", help ) ] ] [ text output ]
                    , Html.node "tree-terminal" [ A.id "tty", A.hidden (not m.terminal || help), A.attribute "aria-hidden" "true", A.property "frame" (J.string m.frame.stdout), A.property "ansi" (J.string m.frame.ansi) ] []
                    ]
                , p [ A.class "fine" ]
                    [ text
                        (if help then
                            ""

                         else
                            m.frame.stderr
                        )
                    ]
                ]
            , div [ A.class "options" ]
                [ div [ A.class "bar" ] [ h2 [] [ text "Shape the tree" ], action "reset" Reset "Reset ↺" ]
                , controls disabled m.frame
                , p [ A.id "hint" ] [ text "Enter a command or flags. ↑ and ↓ recall commands." ]
                , action "try-note" Try noteExample
                , p [ A.class "fine" ] [ text "Use empty quotes to clear a note. Reset or reload clears all edits." ]
                , p [ A.id "status" ]
                    [ text
                        (if m.terminal then
                            "Ghostty · Cobalt2 · * marks a closed folder."

                         else
                            "Plain text · * marks a closed folder."
                        )
                    ]
                ]
            ]
        , div [ A.id "replay" ]
            [ div [ A.class "bar" ] [ h2 [] [ text "Recreate this view" ], button [ A.id "copy", E.onClick Copy ] [ text m.copy ] ]
            , pre [ A.id "commands" ] [ text (commands m) ]
            ]
        ]


controls : Bool -> Frame -> Html Msg
controls disabled f =
    let
        flags : String -> String -> String
        flags name v =
            let
                folder : String -> String -> String
                folder path mode =
                    let
                        selected : String
                        selected =
                            if path == name then
                                v

                            else
                                mode
                    in
                    if selected == "--hide" then
                        "--hide " ++ path

                    else
                        "--show " ++ path ++ " " ++ selected ++ " " ++ path

                toggle : String -> Bool -> String
                toggle flag active =
                    if (name == flag) /= active then
                        flag

                    else
                        ""
            in
            String.join " "
                [ "--depth"
                , if name == "depth" then
                    v

                  else
                    String.fromInt f.depth
                , folder ".git" f.folders.git
                , folder "build" f.folders.build
                , if (name == "--hide assets") /= f.folders.assets then
                    "--hide assets"

                  else
                    "--show assets"
                , toggle "--no-notes" (not f.notes)
                , if (name == "--no-color") /= not f.color then
                    "--no-color"

                  else
                    "--color"
                ]

        radio : String -> String -> List ( String, String ) -> Html Msg
        radio name selected choices =
            fieldset [ A.disabled disabled ]
                (legend [] [ text name ]
                    :: List.map
                        (\( v, title ) ->
                            label [] [ input [ A.type_ "radio", A.name name, A.value v, A.checked (selected == v), E.onCheck (\_ -> Preset (flags name v)) ] [], text title ]
                        )
                        choices
                )

        options : List ( String, String )
        options =
            [ ( "--close", "Closed" ), ( "--open", "Open" ), ( "--hide", "Hidden" ) ]

        check : String -> String -> Bool -> Html Msg
        check flag title active =
            label [] [ input [ A.type_ "checkbox", A.value flag, A.checked active, A.disabled disabled, E.onCheck (\_ -> Preset (flags flag "")) ] [], text title ]
    in
    div [ A.id "controls" ]
        [ radio "depth" (String.fromInt f.depth) (List.map (\s -> ( s, s )) [ "1", "2", "3", "4" ])
        , radio ".git" f.folders.git options
        , radio "build" f.folders.build options
        , check "--hide assets" "Hide assets" f.folders.assets
        , check "--no-notes" "Hide notes" (not f.notes)
        , check "--no-color" "No color" (not f.color)
        ]
