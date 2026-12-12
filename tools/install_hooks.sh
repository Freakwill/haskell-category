#!/bin/sh
# 安装本仓库的 git 钩子。
cd "$(git rev-parse --show-toplevel)" || exit 1
cp tools/pre-commit.sample .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit
echo "pre-commit 已安装"
