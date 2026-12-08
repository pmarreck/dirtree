# The pre-incident layout had 227 notes in the parent, and no child state.
test_depth_and_rewrite_preserve_annotations() {
	new_tmpdir >/dev/null || return 1
	check_state_preservation "${TEST_TEMP_PATHS[-1]}"
}

check_state_preservation() (
	local fixture=$1 i
	export HOME="$fixture/home" XDG_CACHE_HOME="$fixture/cache" DIRTREE_LANG=en
	cd "$fixture" || return 1
	mkdir -p home project/tests || return 1
	{
		printf 'ver=1.2\ndepth=2\n\nannotate=[\n'
		for ((i=1; i<=226; i++)); do
			printf '\tfile-%03d = note %03d with = in the description\n' "$i" "$i"
		done
		printf '\ttombstone.txt = \n]\n\nfuture_setting=keep this\n'
	} > before || return 1
	cp before project/.dirtree-state || return 1
	cd project/tests || return 1
	"$DIRTREE_BIN" --simple --depth 3 > ../../stdout 2> ../../stderr || return 1
	if [[ -e .dirtree-state ]]; then
		echo 'temporary depth created child state' >&2
		return 1
	fi
	cmp ../../before ../.dirtree-state || return 1
	"$DIRTREE_BIN" depth=3 > ../../stdout 2> ../../stderr || return 1
	rg -qx 'depth=3' .dirtree-state || return 1
	! rg -q '^annotate=' .dirtree-state || return 1
	cmp ../../before ../.dirtree-state || return 1

	cd .. || return 1
	"$DIRTREE_BIN" depth=3 > ../stdout 2> ../stderr || return 1
	rg -qx 'depth=3' .dirtree-state || return 1
	# Old files can have a space after an empty value. Preserve the entry
	# while checking that the rewrite emits it without that space.
	sed -n '/^annotate=\[/,/^\]/{s/^\([[:blank:]]*tombstone\.txt =\) $/\1/;p;}' ../before > ../before-notes || return 1
	sed -n '/^annotate=\[/,/^\]/p' .dirtree-state > ../saved-notes || return 1
	cmp ../before-notes ../saved-notes || return 1
	rg -qx 'future_setting=keep this' .dirtree-state || return 1
	cp .dirtree-state ../after-depth || return 1
	"$DIRTREE_BIN" rewrite-settings > ../stdout 2> ../stderr || return 1
	cmp ../after-depth .dirtree-state
)
