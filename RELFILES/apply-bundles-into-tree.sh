#!/bin/bash
#
# apply-bundles-into-tree-v2.sh
#
# Like apply-bundles-into-tree.sh but with handling for the special projects:
#   - external/v4l-utils       : FULL bundle (no AOSP base). init empty repo + fetch branch.
#   - external/libdisplay-info : FULL bundle (no AOSP base). init empty repo + fetch branch.
#   - external/mesa3d          : based on freedesktop UPSTREAM tag mesa-24.3.3,
#                                clone upstream + checkout tag + fetch + merge FETCH_HEAD.
#   - everything else          : incremental DELTA bundle on top of AOSP base tag.
#
# Renesas bundles may store the head as refs/heads/<rev> OR
# refs/remotes/rzg_android/<rev>; both are handled.
#
# Usage:
#   ./apply-bundles-into-tree-v2.sh /path/to/aosp/source/tree
#
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XML_FILE="$SCRIPT_DIR/../modified-aosp-projects.xml"
RELFILES_DIR="$SCRIPT_DIR"
RESULT_BRANCH="android15_tag_r23"

# mesa upstream (not on AOSP)
MESA_UPSTREAM_URL="https://gitlab.freedesktop.org/mesa/mesa"
MESA_BASE_TAG="mesa-24.3.3"

TREE="${1:-}"
if [ -z "$TREE" ] || [ ! -d "$TREE" ]; then
    echo "Usage: $0 /path/to/aosp/source/tree"
    exit 1
fi

command -v xmllint >/dev/null 2>&1 || { echo "ERROR: xmllint not found"; exit 1; }
command -v git     >/dev/null 2>&1 || { echo "ERROR: git not found";     exit 1; }

ok=0; fail=0; skip=0

# Find the ref a bundle exposes for the wanted revision (heads or rzg_android remote).
find_bundle_ref() {
    local bundle="$1" rev="$2" r
    while read -r _ r; do
        case "$r" in
            "refs/heads/$rev"|"refs/remotes/rzg_android/$rev") echo "$r"; return ;;
        esac
    done < <(git bundle list-heads "$bundle" 2>/dev/null)
}

first_bundle_ref() {
    git bundle list-heads "$1" 2>/dev/null | awk '{print $2}' | head -n1
}

# --- FULL bundle: whole branch, no prerequisite. Init empty repo and fetch. ---
apply_full_bundle() {
    local repo_dir="$1" bundle_file="$2" revision="$3"
    mkdir -p "$repo_dir"
    pushd "$repo_dir" >/dev/null || return 1
    [ -d .git ] || git init -q

    local ref
    ref=$(find_bundle_ref "$bundle_file" "$revision")
    [ -z "$ref" ] && ref=$(first_bundle_ref "$bundle_file")
    if [ -z "$ref" ]; then echo "   FAIL: no head in bundle"; popd >/dev/null; return 1; fi

    echo "   (full bundle) fetching $ref -> $revision"
    if ! git fetch "$bundle_file" "$ref:refs/heads/$revision" >/dev/null 2>&1; then
        echo "   FAIL: fetch from full bundle failed"; popd >/dev/null; return 1
    fi
    git checkout -q -B "$revision" "refs/heads/$revision" 2>/dev/null
    git branch -f "$RESULT_BRANCH" "refs/heads/$revision" >/dev/null 2>&1
    echo "   OK: checked out $revision (full branch)"
    popd >/dev/null; return 0
}

# --- MESA: clone freedesktop upstream tag, then fetch + merge delta bundle. ---
apply_mesa_bundle() {
    local repo_dir="$1" bundle_file="$2" revision="mesa-24.3.3_android15"
    if [ ! -d "$repo_dir/.git" ]; then
        echo "   (mesa) cloning $MESA_UPSTREAM_URL ..."
        mkdir -p "$(dirname "$repo_dir")"
        git clone -q "$MESA_UPSTREAM_URL" "$repo_dir" || { echo "   FAIL: clone"; return 1; }
    fi
    pushd "$repo_dir" >/dev/null || return 1

    if ! git rev-parse --verify --quiet "refs/tags/$MESA_BASE_TAG" >/dev/null; then
        echo "   (mesa) fetching tag $MESA_BASE_TAG ..."
        git fetch -q origin "refs/tags/$MESA_BASE_TAG:refs/tags/$MESA_BASE_TAG" 2>/dev/null
    fi
    git checkout -q -B "$MESA_BASE_TAG" "refs/tags/$MESA_BASE_TAG" 2>/dev/null

    if ! git bundle verify "$bundle_file" >/dev/null 2>&1; then
        echo "   FAIL: mesa bundle prereq not met (need $MESA_BASE_TAG)"; popd >/dev/null; return 1
    fi
    echo "   (mesa) fetch + merge delta ..."
    git fetch "$bundle_file" "${revision}:${revision}" >/dev/null 2>&1 || { echo "   FAIL: fetch"; popd >/dev/null; return 1; }
    if ! git merge --no-edit FETCH_HEAD >/dev/null 2>&1; then
        echo "   FAIL: merge FETCH_HEAD (resolve conflicts manually)"; popd >/dev/null; return 1
    fi
    git branch -f "$RESULT_BRANCH" HEAD >/dev/null 2>&1
    echo "   OK: mesa delta merged on $MESA_BASE_TAG"
    popd >/dev/null; return 0
}

# --- STANDARD delta bundle on top of AOSP base tag (returns 2 to skip). ---
apply_delta_bundle() {
    local repo_dir="$1" bundle_file="$2" revision="$3"
    if [ ! -d "$repo_dir/.git" ]; then
        echo "   SKIP: project not in tree ($repo_dir)"; return 2
    fi
    pushd "$repo_dir" >/dev/null || return 1

    if ! git bundle verify "$bundle_file" >/dev/null 2>&1; then
        echo "   FAIL: bundle prereq not met in this tree"; popd >/dev/null; return 1
    fi

    local ref
    ref=$(find_bundle_ref "$bundle_file" "$revision")
    [ -z "$ref" ] && ref=$(first_bundle_ref "$bundle_file")
    if [ -z "$ref" ]; then echo "   FAIL: no head in bundle"; popd >/dev/null; return 1; fi

    if ! git fetch "$bundle_file" "$ref:refs/heads/$RESULT_BRANCH" >/dev/null 2>&1; then
        echo "   FAIL: could not fetch fixes"; popd >/dev/null; return 1
    fi
    if git rev-parse --verify --quiet "refs/heads/$RESULT_BRANCH" >/dev/null; then
        git checkout -q -B "$RESULT_BRANCH" "refs/heads/$RESULT_BRANCH" 2>/dev/null
        echo "   OK: checked out $RESULT_BRANCH"; popd >/dev/null; return 0
    fi
    echo "   FAIL: could not fetch fixes"; popd >/dev/null; return 1
}

# ----------------------------------------------------------------------------
# Main loop
# ----------------------------------------------------------------------------
COUNT=$(xmllint --xpath 'count(//project)' "$XML_FILE")
for ((i=1; i<=COUNT; i++)); do
    path=$(xmllint --xpath "string(//project[$i]/@path)" "$XML_FILE")
    revision=$(xmllint --xpath "string(//project[$i]/@revision)" "$XML_FILE")
    [ -z "$path" ] && continue

    bundle_file="$RELFILES_DIR/$path/${path//\//-}.bundle"
    repo_dir="$TREE/$path"

    echo "---- $path (rev=$revision) ----"

    if [ ! -f "$bundle_file" ]; then
        echo "   SKIP: no bundle"; skip=$((skip+1)); continue
    fi

    rc=0
    case "$path" in
        external/v4l-utils|external/libdisplay-info)
            apply_full_bundle  "$repo_dir" "$bundle_file" "$revision"; rc=$? ;;
        external/mesa3d)
            apply_mesa_bundle  "$repo_dir" "$bundle_file";            rc=$? ;;
        *)
            apply_delta_bundle "$repo_dir" "$bundle_file" "$revision"; rc=$? ;;
    esac

    case "$rc" in
        0) ok=$((ok+1)) ;;
        2) skip=$((skip+1)) ;;
        *) fail=$((fail+1)) ;;
    esac
done

echo
echo "Done. OK=$ok SKIP=$skip FAIL=$fail"
[ "$fail" -eq 0 ]
