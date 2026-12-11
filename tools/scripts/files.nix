# Every script as a plain file, under the name its package in default.nix
# installs it as, grouped by its directory here:
#
#   { tmux = { "tmux-popup-newwin.sh" = ./tmux/popup-newwin.sh; ... }; git = { ... }; ... }
#
# For a consumer that puts the files on PATH as they are and lets their
# dependencies resolve from the system rather than from runtimeInputs
# (dotfiles-term, which also copies them to machines without Nix). Builtins
# only, so reading it costs no nixpkgs. The naming rule is default.nix's: the
# tmux ones gain a `tmux-` prefix unless they already carry it. The `names`
# check in flake.nix keeps the two in step.
let
  inherit (builtins)
    attrNames
    filter
    listToAttrs
    match
    readDir
    substring
    ;

  entries = path: readDir path;
  isScript = type: name: type == "regular" && match ".*\\.(sh|py)" name != null;
  exportName =
    category: name:
    if category == "tmux" && substring 0 5 name != "tmux-" then "tmux-${name}" else name;

  category =
    name:
    let
      dir = ./. + "/${name}";
      files = entries dir;
    in
    listToAttrs (
      map (file: {
        name = exportName name file;
        value = dir + "/${file}";
      }) (filter (file: isScript files.${file} file) (attrNames files))
    );

  top = entries ./.;
in
listToAttrs (
  map (name: {
    inherit name;
    value = category name;
  }) (filter (name: top.${name} == "directory") (attrNames top))
)
