module Engine exposing (Folders, Frame, Outcome(..), decode, reply)

import Json.Decode as D exposing (Decoder)


type alias Frame =
    { stdout : String, ansi : String, stderr : String, saved : String, depth : Int, color : Bool, notes : Bool, folders : Folders }


type alias Folders =
    { git : String, build : String, assets : Bool }


type Outcome
    = View Bool Frame
    | Help String
    | Failed Int String


decode : Decoder Frame
decode =
    D.map8 Frame
        (D.field "stdout" D.string)
        (D.field "ansi" D.string)
        (D.field "stderr" D.string)
        (D.field "saved" D.string)
        (D.field "depth" D.int)
        (D.field "color" D.bool)
        (D.field "notes" D.bool)
        (D.map3 Folders (D.field "git" mode) (D.field "build" mode) (D.field "assets" D.bool))


mode : Decoder String
mode =
    D.string
        |> D.andThen
            (\s ->
                if List.member s [ "--hide", "--close", "--open" ] then
                    D.succeed s

                else
                    D.fail "Invalid folder mode"
            )



-- @big_o {"function":"Engine.reply","id":"decode_result","n":"response bytes","work":"decoded bytes","model":"O(n)"}


reply : Decoder Outcome
reply =
    D.map2 Tuple.pair (D.field "kind" D.string) (D.field "code" D.int)
        |> D.andThen
            (\pair ->
                case pair of
                    ( "listing", 0 ) ->
                        D.map (View False) decode

                    ( "saved", 0 ) ->
                        D.map (View True) decode

                    ( "help", 0 ) ->
                        D.map Help (D.field "stdout" D.string)

                    ( "failure", code ) ->
                        if code > 0 then
                            D.map (Failed code) (D.field "stderr" D.string)

                        else
                            D.fail "Failure needs an exit code"

                    _ ->
                        D.fail "Unrecognized engine result"
            )
