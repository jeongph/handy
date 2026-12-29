#!/bin/bash
set -e

# Fields
repository_name=""

# Run
if [ -e .git ]; then
    echo "❌ 이미 git 저장소입니다. 기존 이력을 덮어쓰지 않도록 중단합니다: $PWD" >&2
    exit 1
fi

echo -e "✨ Enter target repository link: "
read -r repository_name || true   # 줄바꿈 없이 끝난 입력도 받는다
if [ -z "$repository_name" ]; then
    echo "❌ 원격 저장소 링크가 필요합니다." >&2
    exit 1
fi

git init
git add --all
git commit -m "init: initialize"
git remote add origin "$repository_name"
git branch -M main
git push -u origin main
