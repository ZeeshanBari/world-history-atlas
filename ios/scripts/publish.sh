#!/bin/bash
# Keeps the newest pictures and log of a job in the repository, at refs/ci/<name> (not a branch).
# usage: publish.sh <name> <file or folder>...
set -e
out=$(mktemp -d); name=$1; shift
for f in "$@"; do [ -e "$f" ] && cp -R "$f" "$out/"; done
find "$out" -name '*.png' -exec sips -Z 1300 {} \; >/dev/null
url=$(git remote get-url origin); auth=$(git config --get-all http.https://github.com/.extraheader || true)
cd "$out"; git init -q; git add -A
git -c user.name=ci -c user.email=ci@users.noreply.github.com commit -qm "$name $GITHUB_RUN_ID"
for i in 1 2 3; do
  git -c http.https://github.com/.extraheader="${auth:-AUTHORIZATION: basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64)}" push -qf "$url" "HEAD:refs/ci/$name" && exit 0
  sleep 10
done
exit 1
