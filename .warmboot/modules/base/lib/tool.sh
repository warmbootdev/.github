#!/usr/bin/env bash
# Sourced by checks. tool NAME IMAGE ARGS...: the local NAME if installed, else
# the pinned IMAGE with the repository mounted read-only at /repo. A worktree's git
# directory lies outside it, so there both are mounted, at their own paths: the
# worktree's .git file names the other one.
tool() {
  local name="$1" image="$2" at=/repo common
  local mounts=()
  shift 2
  if command -v "$name" > /dev/null; then
    "$name" "$@"
  elif command -v docker > /dev/null; then
    common="$(git rev-parse --path-format=absolute --git-common-dir 2> /dev/null || true)"
    if [[ -n "$common" && "$common" != "$PWD"/* ]]; then
      at="$PWD"
      mounts=(-v "$common:$common:ro")
    fi
    docker run --rm --user "$(id -u):$(id -g)" "${mounts[@]}" -v "$PWD:$at:ro" -w "$at" "$image" "$@"
  else
    echo "$name is not installed and docker is not available" >&2
    return 127
  fi
}

# tracked PATHSPEC...: files git tracks or would track, minus std's own. Filtered
# afterwards rather than with an exclude pathspec: git 2.43 returns nothing when
# every positive pathspec shares a directory (.github/workflows/) and one is excluded.
tracked() {
  git ls-files --cached --others --exclude-standard -- "$@" | grep -v '^\.warmboot/' || true
}

# changed: the files a CI run's change touches, one per line, deletions included:
# STD_HEAD against its merge base with STD_BASE. Fails when there is no change to
# compare (a local run, a branch's first push, a base the clone does not have); the
# caller then checks everything.
changed() {
  local base="${STD_BASE:-}" head="${STD_HEAD:-}" from
  [[ -n "$base" && -n "$head" && ! "$base" =~ ^0+$ ]] || return 1
  from="$(git merge-base "$base" "$head" 2> /dev/null)" || return 1
  git -c core.quotePath=false diff --name-only --no-renames "$from" "$head"
}
