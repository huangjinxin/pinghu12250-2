#!/bin/bash
# sync.sh - Git 智能同步脚本
# 用途：解决 AI CLI 修改代码后 Git 无法检测变化的问题
# 使用：./sync.sh [push|pull]

set -e  # 遇到错误立即退出

MODE=$1

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# 检查是否在 Git 仓库中
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    print_error "当前目录不是 Git 仓库"
    exit 1
fi

# Push 模式：将本地代码推送到 GitHub
do_push() {
    print_info "🚀 开始推送模式"
    echo ""

    # 1. 刷新 Git 索引
    print_info "📝 刷新 Git 索引..."
    git update-index -q --refresh || true

    # 2. 扫描工作区变化
    print_info "📦 扫描工作区变化..."
    git add -A

    # 3. 检查是否有变化
    if git diff --cached --quiet; then
        print_success "没有变化需要推送"
        echo ""
        print_info "当前分支状态："
        git status -sb
        exit 0
    fi

    # 4. 显示变化统计
    echo ""
    print_info "📊 变化统计："
    git diff --cached --stat
    echo ""

    # 5. 提交
    TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
    print_info "💾 创建提交..."
    git commit -m "sync: AI 代码同步 - $TIMESTAMP" -m "🤖 通过 sync.sh 自动同步"

    # 6. 推送到远程（以本地快照为准覆盖云端）
    CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
    print_info "🌐 获取远程状态..."
    git fetch origin

    print_info "☁️  推送本地快照到 GitHub ($CURRENT_BRANCH)..."
    if git rev-parse --abbrev-ref --symbolic-full-name "@{u}" > /dev/null 2>&1; then
        git push --force-with-lease origin "$CURRENT_BRANCH"
    else
        git push -u --force-with-lease origin "$CURRENT_BRANCH"
    fi

    echo ""
    print_success "推送完成！"
    print_info "查看提交历史：git log --oneline -3"
}

# Pull 模式：从 GitHub 拉取最新代码
do_pull() {
    print_info "⬇️  开始拉取模式"
    echo ""

    CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD)
    UPSTREAM=$(git rev-parse --abbrev-ref --symbolic-full-name "@{u}" 2>/dev/null || echo "origin/$CURRENT_BRANCH")

    print_warning "pull 模式会以远端状态强制覆盖本地工作区（含未跟踪与忽略文件）"
    echo ""

    # 1. 获取远程更新
    print_info "🌐 从 GitHub 获取更新..."
    git fetch origin

    # 2. 检查同步状态
    LOCAL=$(git rev-parse @)
    REMOTE=$(git rev-parse "$UPSTREAM")

    if [ "$LOCAL" != "$REMOTE" ]; then
        print_info "发现远程更新："
        git log --oneline --graph --decorate HEAD.."$UPSTREAM" | head -5
        echo ""
    else
        print_info "远程提交未变化，仍将按远端状态重建本地工作区"
        echo ""
    fi

    # 3. 强制同步到远程状态
    print_info "📥 重置到远端状态..."
    git reset --hard "$UPSTREAM"

    # 4. 清理未跟踪和忽略文件
    print_info "🧹 删除未跟踪和忽略文件..."
    git clean -ffdx

    echo ""
    print_success "同步完成！"
    print_info "当前分支状态："
    git status -sb
}

# 显示使用帮助
show_help() {
    echo "Git 智能同步脚本"
    echo ""
    echo "用途："
    echo "  解决 AI CLI 修改代码后，Git 无法检测到文件变化的问题"
    echo ""
    echo "使用方法："
    echo "  ./sync.sh push    - 将本地代码推送到 GitHub"
    echo "  ./sync.sh pull    - 从 GitHub 拉取最新代码"
    echo "  ./sync.sh help    - 显示此帮助信息"
    echo ""
    echo "工作原理："
    echo "  push 模式："
    echo "    1. 刷新 Git 索引 (git update-index --refresh)"
    echo "    2. 扫描工作区变化 (git add -A)"
    echo "    3. 生成当前本地整仓快照提交"
    echo "    4. 使用 --force-with-lease 覆盖远程当前分支"
    echo ""
    echo "  pull 模式："
    echo "    1. 获取远程状态"
    echo "    2. 无论本地是否有修改，都以远端状态覆盖本地当前分支"
    echo "    3. 执行 git reset --hard"
    echo "    4. 执行 git clean -ffdx 删除未跟踪和忽略文件"
    echo ""
    echo "示例："
    echo "  # 在开发机器上（AI 修改代码后）"
    echo "  ./sync.sh push"
    echo ""
    echo "  # 在服务器上（需要同步最新代码）"
    echo "  ./sync.sh pull"
}

# 主逻辑
case "$MODE" in
    push)
        do_push
        ;;
    pull)
        do_pull
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        print_error "无效的参数: $MODE"
        echo ""
        show_help
        exit 1
        ;;
esac
