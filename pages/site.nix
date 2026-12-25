{ pkgs, dirtree, engine, elmApp, elmChecks, zigDeps }:
let
  shared = "https://raw.githubusercontent.com/pmarreck/xattr_stream/9bc6368c499c60d5c1f307ad6afacb800ba555a2/web/shared/ghostty/v1";
  renderer = pkgs.fetchurl {
    url = "${shared}/ghostty.mjs";
    hash = "sha256-4sC0jIh7OLUTU6kNE2cW43DKs7nJf4/pnHjfZ3X5mZI=";
  };
  license = pkgs.fetchurl {
    url = "${shared}/LICENSE";
    sha256 = "233db9f084bb3023c30c1b465ac2cea3a18c1caaf6bc455ccab316c7f2316276";
  };
  ghostty = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ghostty-web/-/ghostty-web-0.4.0.tgz";
    hash = "sha256-kL9HO2x/Q6teUu6Y2CleBPscawe5KOl5VInfHoy4gC4=";
  };
in
pkgs.runCommand "dirtree-pages" {
  strictDeps = true;
  nativeBuildInputs = [ dirtree pkgs.nodejs pkgs.pandoc pkgs.imagemagick ];
  disallowedReferences = [ dirtree pkgs.nodejs ];
} ''
  export HOME="$TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/config" XDG_CACHE_HOME="$HOME/cache" XDG_DATA_HOME="$HOME/data"
  export XDG_STATE_HOME="$HOME/state" XDG_RUNTIME_DIR="$HOME/runtime"
  mkdir -m 700 -p "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME"
  mkdir "$out"
  test -e ${elmChecks}
  tar -xzf ${ghostty} package/dist/ghostty-web.umd.cjs package/LICENSE
  tar -xOzf ${zigDeps}/p/pcre2-*.tar.gz --wildcards '*/LICENCE.md' > pcre-license
  node ${./.}/generate.mjs ${../README.md} "$out" ${elmApp}/elm.min.js ${engine}/bin/dirtree.wasm ${renderer} ${license}
  node ${../tests/pages.mjs} "$out/README.html" ${../README.md}
  magick ${../assets/images/overview.png} -resize 1200x630 -background '#132738' -gravity center -extent 1200x630 -strip "$out/preview.png"
  magick -background none ${./icon.svg} -resize 180x180 -strip "$out/icon.png"
  cp "$out/README.html" "$out/index.html"
''
