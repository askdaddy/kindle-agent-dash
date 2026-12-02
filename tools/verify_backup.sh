#!/bin/sh
# 校验 backup/ 里的文件是否与备份时记录的一致。
# 用法：sh tools/verify_backup.sh

cd "$(dirname "$0")/../backup" || exit 1
status=0

echo "== 1/2 与备份时记录的 SHA-256 比对（checksums.sha256）=="
if shasum -a 256 -c checksums.sha256 --quiet; then
    echo "全部一致"
else
    echo "有文件不一致或缺失，见上面的 FAILED 行"
    status=1
fi

echo "== 2/2 与 GitHub 发布页公布的 digest 比对（upstream-digests.sha256）=="
if [ -f upstream-digests.sha256 ]; then
    if shasum -a 256 -c upstream-digests.sha256 --quiet; then
        echo "全部一致"
    else
        echo "有文件与 GitHub 公布的 digest 不一致"
        status=1
    fi
else
    echo "没有 upstream-digests.sha256，跳过"
fi

if [ "$status" -eq 0 ]; then
    echo "备份完整"
else
    echo "备份有问题"
fi
exit "$status"
