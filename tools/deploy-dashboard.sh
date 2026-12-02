#!/bin/sh
# 把看板客户端装到 Kindle 的 USB 存储上。在 Mac 上运行，不在 Kindle 上运行。
#
# 内容来自两处，后者覆盖前者：
#   backup/dashboard/kindle-dash-pw3/pw3-v0.3.0/kindle-dash-pw3-v0.3.0.tgz
#       kindle-dash-pw3 的安装包，含 dashboard/ 和 documents/ 两个目录
#   kindle-device/
#       按 Kindle 上 /mnt/us 的目录结构存放的我们自己的文件：
#       dashboard/local/env.sh  看板设置，覆盖安装包自带的默认设置
#       documents/*.sh          资料库里的脚本，其中 Dashboard Test.sh 替换安装包自带的同名脚本
#
# 用法（Kindle 接在 USB 上并处于 USB 驱动器模式时，在项目根目录执行）：
#   sh tools/deploy-dashboard.sh                    安装到 /Volumes/KINDLE
#   sh tools/deploy-dashboard.sh --kindle <挂载路径>  卷名不是 KINDLE 时指定路径
#   sh tools/deploy-dashboard.sh --eject            装完安全弹出
#   sh tools/deploy-dashboard.sh --keep-env         保留 Kindle 上已有的看板设置，升级时用
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEVICE=$ROOT/kindle-device
KIT=$ROOT/backup/dashboard/kindle-dash-pw3/pw3-v0.3.0/kindle-dash-pw3-v0.3.0.tgz
KIT_SHA256=969f240200336c80975d31497df16d1ab372ce4863ac22804bef7c1a94b9e5a4

KINDLE=/Volumes/KINDLE
KEEP_ENV=false
EJECT=false
while [ $# -gt 0 ]; do
    case $1 in
        --kindle) KINDLE=$2; shift 2 ;;
        --keep-env) KEEP_ENV=true; shift ;;
        --eject) EJECT=true; shift ;;
        *) echo "未知参数：$1" >&2; exit 2 ;;
    esac
done

[ -f "$KIT" ] || { echo "找不到安装包：$KIT" >&2; exit 1; }
echo "$KIT_SHA256  $KIT" | shasum -a 256 -c --quiet || { echo "安装包校验失败：$KIT" >&2; exit 1; }
[ -f "$KINDLE/system/version.txt" ] || { echo "$KINDLE 不是 Kindle 的 USB 存储卷" >&2; exit 1; }
echo "设备：$(cat "$KINDLE/system/version.txt")"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
tar -xzf "$KIT" -C "$STAGE"

# kindle-device/ 下我们自己的文件覆盖安装包的同名文件：
# 打过补丁的 dashboard/dash.sh、看板设置、资料库里的脚本。
cp -XR "$DEVICE/dashboard/." "$STAGE/dashboard/"
cp -XR "$DEVICE/documents/." "$STAGE/documents/"
mkdir -p "$STAGE/dashboard/logs"

# 资料库只保留 Start Dashboard 一个入口：安装包自带的测试脚本不装。
rm -f "$STAGE/documents/Dashboard Test.sh"

# --keep-env 且设备上已有设置时，沿用设备上的设置。要把它带回暂存目录，
# 否则上面拷进来的项目设置会把它覆盖掉。
if [ "$KEEP_ENV" = true ] && [ -f "$KINDLE/dashboard/local/env.sh" ]; then
    echo "保留 Kindle 上已有的看板设置"
    cp "$KINDLE/dashboard/local/env.sh" "$STAGE/dashboard/local/env.sh"
fi

# -X 不拷扩展属性。Kindle 的存储是 FAT32，存不了扩展属性，带上会生成 ._ 伴生文件。
# 拷的是目录内容，这样再次部署时不会多套一层目录。
mkdir -p "$KINDLE/dashboard"
cp -XR "$STAGE/dashboard/." "$KINDLE/dashboard/"
cp -XR "$STAGE/documents/." "$KINDLE/documents/"

# 只处理这次拷过去的文件：系统仍可能给它们补上扩展属性，逐个清掉，再回读比对。
# 文件名里有空格，所以按行遍历，不能放进以空格分隔的变量。
fail=0
copied=$(cd "$STAGE" && find dashboard documents -type f | sort)
while IFS= read -r f; do
    [ -n "$f" ] || continue
    xattr -c "$KINDLE/$f" 2>/dev/null || true
    want=$(shasum -a 256 "$STAGE/$f" 2>/dev/null | cut -d' ' -f1)
    got=$(shasum -a 256 "$KINDLE/$f" 2>/dev/null | cut -d' ' -f1)
    if [ -z "$want" ] || [ "$want" != "$got" ]; then
        echo "校验失败：$f" >&2
        fail=1
    fi
done <<EOF
$copied
EOF

# 清掉我们自己文件的伴生文件，不动 documents 里其他内容。
# 新建 dashboard 目录时，macOS 还会在 Kindle 根目录留下一个 ._dashboard。
sidecar_of() { echo "$KINDLE/$(dirname "$1")/._$(basename "$1")"; }
find "$KINDLE/dashboard" -name '._*' -delete
xattr -c "$KINDLE/dashboard" 2>/dev/null || true
rm -f "$KINDLE/._dashboard"
while IFS= read -r f; do
    [ -n "$f" ] && rm -f "$(sidecar_of "$f")"
done <<EOF
$copied
EOF

# 移除不再部署的测试入口（此前版本装过，按需清理）。
rm -f "$KINDLE/documents/Dashboard Test.sh" "$KINDLE/documents/jb-verify.sh"
rm -f "$KINDLE/documents/._Dashboard Test.sh" "$KINDLE/documents/._jb-verify.sh"
# 移除崩溃收集残留。dmcc 有两种命名：应用名开头（cvm_*、KPPMainAppV2_*）
# 或日期开头（Dec_01_…，形如 月份_日_时分秒_年）。
find "$KINDLE/documents" -maxdepth 1 \( -name 'cvm_*' -o -name 'KPPMainAppV2_*' \
    -o -name '[A-Z][a-z][a-z]_[0-9][0-9]_*' \) -exec rm -rf {} +

# 关闭系统的崩溃收集弹窗和核心转储。越狱为开放调试功能给设备打了调试标记，
# 每次停原装界面都会触发 dmcc 收集并弹「bug 收集」框。这两个空标记文件是 dmcc
# 自身认可的开关（MobileRead 多机型验证过），删除文件即恢复默认。
# 注意名字必须一字不差、无扩展名；代价是真崩溃时不再生成报告文件。
: >"$KINDLE/DISABLE_CORE_DUMP"
: >"$KINDLE/DISABLE_CORE_DUMP_ALERT"
for f in DISABLE_CORE_DUMP DISABLE_CORE_DUMP_ALERT; do
    [ -f "$KINDLE/$f" ] || { echo "标记文件缺失：$f" >&2; fail=1; }
done
sync
left=$(find "$KINDLE/dashboard" -name '._*' | wc -l | tr -d ' ')
if [ -e "$KINDLE/._dashboard" ]; then left=$((left + 1)); fi
while IFS= read -r f; do
    if [ -n "$f" ] && [ -e "$(sidecar_of "$f")" ]; then left=$((left + 1)); fi
done <<EOF
$copied
EOF
[ "$left" = 0 ] || { echo "还有 $left 个 ._ 伴生文件没有清掉" >&2; fail=1; }
[ "$fail" = 0 ] || { echo "安装没有完成，先不要在 Kindle 上运行看板。" >&2; exit 1; }

echo "已安装："
echo "$copied" | sed 's#^#  #'
echo "已从资料库移除测试入口（Dashboard Test、JB Verify），只保留 Start Dashboard。"
echo "崩溃收集弹窗：已关闭（根目录 DISABLE_CORE_DUMP / DISABLE_CORE_DUMP_ALERT）"
echo "看板设置里的图片地址：$(grep '^DASH_URL=' "$KINDLE/dashboard/local/env.sh")"

if [ "$EJECT" = true ]; then
    diskutil eject "$KINDLE"
    echo "已弹出。拔掉 USB 线，想跑看板时在资料库点开 Start Dashboard；想退出按一下电源键。"
else
    echo "接下来：弹出 Kindle、拔线。想跑看板时在资料库点开 Start Dashboard；想退出按一下电源键。"
fi
