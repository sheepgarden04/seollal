#!/bin/sh
# 씬을 다시 만들고, 바뀐 것이 없는 파일(노드 unique_id만 바뀐 파일)은 원래대로 돌린다.
# Godot은 씬을 저장할 때마다 unique_id를 새로 뽑아서, 그대로 두면 Working Copy에 수십 개 파일이 바뀐 것으로 뜬다.
#   GODOT=godot sh tools/rebuild.sh
set -e
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless -s tools/build_scenes.gd
"$GODOT" --headless --import >/dev/null 2>&1 || true
for f in $(git diff --name-only -- '*.tscn'); do
	if git diff --quiet -I 'unique_id=' -- "$f"; then
		git checkout -- "$f"
	fi
done
git status --short
