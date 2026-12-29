#!/bin/bash
set -e

# 하위 디렉토리에서 실행해도 저장소 전체에 적용한다
root=$(git rev-parse --show-toplevel)
cd "$root"

git rm --cached -r -q .
git add .
git commit -m "feat: Reset gitignore"
