#!/bin/bash

#
# Copyright (C) Renesas Electronics Corporation 2017-2026 All rights reserved.
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
# 
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
# 
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
# THE SOFTWARE.
#

set -eu

TOP=`pwd`

WORK=${TOP}/../mydroid
DATE=`date +"%Y%m%d_%H%M%S"`

echo "Starting $0"

apply_renesas_projects()
{
RENESAS_PROJECTS_XML="../renesas-projects.xml"
TOTAL_RENESAS_PROJECT=$(xmllint --xpath 'count(//project)' "$RENESAS_PROJECTS_XML")
INCREMENTAL_BUNDLE_REPOS=(
  "device/renesas/kernel"
  "device/renesas/bootloaders/u-boot"
  "device/renesas/bootloaders/u-boot_v2024.07"
  "device/renesas/bootloaders/ipl"
  "device/renesas/bootloaders/ipl_2105"
  "vendor/oss/mesa3d"
)

is_incremental_bundle_repo() {
  local repo
  for repo in "${INCREMENTAL_BUNDLE_REPOS[@]}"; do
    [[ "$1" == "$repo" ]] && return 0
  done
  return 1
}

for ((i=1; i<=TOTAL_RENESAS_PROJECT; i++)); do
  path=$(xmllint --xpath "string(//project[$i]/@path)" "$RENESAS_PROJECTS_XML")
  revision=$(xmllint --xpath "string(//project[$i]/@revision)" "$RENESAS_PROJECTS_XML")
  remote=$(xmllint --xpath "string(//project[$i]/@remote)" "$RENESAS_PROJECTS_XML")
  if is_incremental_bundle_repo "$path"; then # Apply bundle (incremental)
    cd $WORK/$path
    case "$path" in
      "device/renesas/bootloaders/u-boot")
        # Remove existing branch (v2021.10/rz_base) if present to avoid conflicts
        git branch -D v2021.10/rz_base 2>/dev/null || true
        git checkout ebb194954cad2170f72fb996816e9ca8451fbc28 -b v2021.10/rz_base
        ;;
      "vendor/oss/mesa3d")
        # Remove existing branch (26.1-rz_base) if present to avoid conflicts
        git branch -D 26.1-rz_base 2>/dev/null || true
        git checkout 97341aa7d7c340c9a4dbec192795dadd733b5846 -b 26.1-rz_base
        ;;
      *)
        echo "No need to change base source code"
        ;;
    esac
    git bundle verify $TOP/$path/*.bundle || {
      echo "ERROR: Bundle verification failed for $path" >&2
      exit 1
    }
    # Remove existing 'bundle' remote if present to avoid conflicts
    git remote remove bundle 2>/dev/null || true
    git remote add bundle $TOP/$path/*.bundle
    git fetch bundle || {
      echo "ERROR: Failed to fetch from bundle for $path" >&2
      exit 1
    }
    # Reset branch to bundle ref instead of deleting/recreating
    if git show-ref --verify --quiet "refs/heads/$revision"; then
      git checkout "$revision"
      git reset --hard "bundle/$revision"
    else
      git checkout -b "$revision" "bundle/$revision"
    fi
    cd $TOP
  else # Apply bundle (full)
    mkdir -p $WORK/$path && cd $WORK/$path
    # Initialize only if not already a git repo
    if [[ ! -d .git ]]; then
      git init
    fi
    git bundle verify $TOP/$path/*.bundle || {
      echo "ERROR: Bundle verification failed for $path" >&2
      exit 1
    }
    # Detach HEAD only if the repo has commits (otherwise fetch works fine)
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
      git checkout --detach
    fi
    # Force-update the ref from the bundle
    git fetch --force $TOP/$path/*.bundle refs/heads/$revision:refs/heads/$revision || {
      echo "ERROR: Failed to fetch from bundle for $path" >&2
      exit 1
    }
    # Reset working tree to match
    git checkout -f "$revision"
    cd $TOP
  fi
  echo "Applied" "$TOP/$path/${path//\//-}.bundle"
  echo "To $WORK/$path successfully"
done
}

apply_aosp_projects()
{
MODIFIED_AOSP_PROJECTS_XML="../modified-aosp-projects.xml"
TOTAL_MODIFIED_AOSP_PROJECT=$(xmllint --xpath 'count(//project)' "$MODIFIED_AOSP_PROJECTS_XML")

for ((i=1; i<=TOTAL_MODIFIED_AOSP_PROJECT; i++)); do
  path=$(xmllint --xpath "string(//project[$i]/@path)" "$MODIFIED_AOSP_PROJECTS_XML")
  revision=$(xmllint --xpath "string(//project[$i]/@revision)" "$MODIFIED_AOSP_PROJECTS_XML")
  remote=$(xmllint --xpath "string(//project[$i]/@remote)" "$MODIFIED_AOSP_PROJECTS_XML")
  cd $WORK/$path
  git bundle verify $TOP/$path/*.bundle || {
    echo "ERROR: Bundle verification failed for $path" >&2
    exit 1
  }
  # Remove existing 'bundle' remote if present to avoid conflicts
  git remote remove bundle 2>/dev/null || true
  git remote add bundle $TOP/$path/*.bundle
  git fetch bundle || {
    echo "ERROR: Failed to fetch from bundle for $path" >&2
    exit 1
  }
  # Reset branch to bundle ref instead of deleting/recreating
  if git show-ref --verify --quiet "refs/heads/$revision"; then
    git checkout "$revision"
    git reset --hard "bundle/$revision"
  else
    git checkout -b "$revision" "bundle/$revision"
  fi
  cd $TOP
  echo "Applied" "$TOP/$path/${path//\//-}.bundle"
  echo "To $WORK/$path successfully"
done
}

#
# prebuilts/gcc/linux-x86/aarch64/gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu
#  (ARM GCC 9.2-2019.12)
#
aarch64-linux-gnu-arm-gcc92()
{
  echo && echo "aarch64-linux-gnu-arm-gcc92:"
  cd ${WORK}
  mkdir -pv prebuilts/gcc/linux-x86/aarch64/
  cd prebuilts/gcc/linux-x86/aarch64/

  if [ -d gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu ]; then
    echo "aarch64-linux-gnu-arm-gcc92 already exists, skip extracting"
  else
    if [ ! -f gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz ]; then
      wget https://developer.arm.com/-/media/Files/downloads/gnu-a/9.2-2019.12/binrel/gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz
    else
      echo "gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz already exists, skip downloading"
    fi
    tar -xJvf gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz || {
      echo "Extraction failed, re-download archive"
      rm -rf gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu
      rm -f gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz
      wget https://developer.arm.com/-/media/Files/downloads/gnu-a/9.2-2019.12/binrel/gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz
      tar -xJvf gcc-arm-9.2-2019.12-x86_64-aarch64-none-linux-gnu.tar.xz
    }
  fi

  cd ${WORK}
}

apply_renesas_projects
apply_aosp_projects
aarch64-linux-gnu-arm-gcc92

echo
echo "Done $0"
echo

