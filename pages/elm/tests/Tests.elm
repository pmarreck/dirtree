module Tests exposing (tests)

import Command
import Engine
import Expect
import Fuzz
import Json.Decode as D
import Json.Encode as J
import Main
import Test exposing (Test, describe, fuzz, test)


tests : Test
tests =
    describe "Browser boundary"
        [ test "reset invalidates an outstanding reply and clears history" <|
            \_ ->
                let
                    step : Main.Msg -> Main.Model -> Main.Model
                    step msg model =
                        Tuple.first (Main.update msg model)

                    initial : Main.Model
                    initial =
                        Main.init J.null |> Tuple.first |> step Main.Reset

                    pending : Main.Model
                    pending =
                        initial |> step (Main.Edit "--help") |> step Main.Run

                    fresh : Main.Model
                    fresh =
                        step Main.Reset pending

                    late : J.Value
                    late =
                        J.object [ ( "id", J.int pending.id ), ( "kind", J.string "copied" ) ]
                in
                Expect.equal ( fresh, [] ) ( step (Main.Result late) fresh, fresh.history )
        , test "preserves quotes, Unicode and empty arguments" <|
            \_ ->
                Expect.equal [ Ok [ "note", "README.md", "The README" ], Ok [ "annotate", "a", "" ], Ok [ "note", "a", "🌙 3" ] ]
                    (List.map Command.argv [ "dirtree note README.md 'The README'", "annotate a \"\"", "note a '🌙 3'" ])
        , test "rejects control text, incomplete input and out of range depths" <|
            \_ ->
                [ "--depth 0", "--depth 5", "--depth 1 --depth 2", "note file 'incomplete", "note a '\u{001B}[2J'" ]
                    |> List.map (Command.argv >> Result.toMaybe)
                    |> Expect.equal (List.repeat 5 Nothing)
        , test "decodes failure separately from success" <|
            \_ ->
                D.decodeString Engine.reply "{\"kind\":\"failure\",\"code\":2,\"stderr\":\"Usage\"}"
                    |> Expect.equal (Ok (Engine.Failed 2 "Usage"))
        , test "missing, null, contradictory, unknown and malformed replies fail" <|
            \_ ->
                [ "{}", "null", "{\"kind\":\"failure\",\"code\":0,\"stderr\":\"\"}", "{\"kind\":\"other\",\"code\":0}", "{\"kind\":\"listing\",\"code\":0,\"stdout\":2}" ]
                    |> List.map (D.decodeString Engine.reply >> Result.toMaybe)
                    |> Expect.equal (List.repeat 5 Nothing)
        , fuzz (Fuzz.listOfLength 20 (Fuzz.oneOfValues [ 'a', ' ', '\'', '"', '雪', '\\' ])) "shell-safe replay" <|
            \chars ->
                let
                    word : String
                    word =
                        String.fromList chars
                in
                Command.argv ("note a " ++ Command.quote word) |> Expect.equal (Ok [ "note", "a", word ])
        ]
