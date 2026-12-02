#!/bin/sh
# 对 kindle-device/dashboard/dash.sh 里 rtc_sleep 的唤醒判断做逻辑测试。
# 在项目根目录执行：sh tools/test-dash-wake-exit.sh
#
# 做法：把 rtc_sleep 函数从 dash.sh 里原样提取出来，桩掉 date、log、sleep、on_power、
# restore_and_exit 和 /sys/power/state 的写入，用可控的假时钟模拟"布好闹钟后挂起、
# 提前醒来"的各种情形，检查 WANT_EXIT 置位与"失败即安全退出"的行为。不碰任何真实设备。
set -u

ROOT=$(cd "$(dirname "$0")/.." && pwd)
DASH=$ROOT/kindle-device/dashboard/dash.sh
[ -f "$DASH" ] || { echo "找不到 $DASH" >&2; exit 2; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/ps"
# /sys/power/state 换成 ps/ 目录下的普通文件，"挂起"就变成一次写入；
# 单独一个目录是为了能单独把它设成只读，模拟挂起失败。
sed "s#/sys/power/state#$WORK/ps/power_state#g" "$DASH" >"$WORK/dash.patched"
awk '/^rtc_sleep\(\) \{$/,/^\}$/' "$WORK/dash.patched" >"$WORK/rtc_sleep.sh"
[ -s "$WORK/rtc_sleep.sh" ] || { echo "没能从 dash.sh 里提取 rtc_sleep 函数" >&2; exit 2; }

BAIL_RC=42

pass=0
failed=0
check() {
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1))
        echo "  PASS  $1"
    else
        failed=$((failed + 1))
        echo "  FAIL  $1: got '$2', expected '$3'"
    fi
}

# 在隔离环境里跑一次 rtc_sleep。参数：
#   $1 时长秒数  $2 提前醒来的秒数（负数=按点醒）  $3 容差  $4 情形（可空）
#     charging：入口时在充电（走醒着计时的分支，不尝试休眠）
#     rtc-ro：RTC 文件只读，模拟闹钟布防失败
#     mem-ro：挂起目标目录只读，模拟写入 /sys/power/state 失败
# 正常结束时输出 "rc0 WANT_EXIT=<0|1>"；走安全退出时以 42 结束。
run_case() {
    duration=$1
    wake_after=$((duration - $2))
    tolerance=$3
    case=${4:-}

    # 两次 date +%s 一次发生在写入 mem（挂起）之前，一次在之后；
    # $(...) 是子 shell，不能用变量计数，用 power_state 文件的存在来区分。
    date() {
        case $* in
        +%s)
            if [ -f "$WORK/ps/power_state" ]; then
                echo $((T0 + wake_after))
            else
                echo "$T0"
            fi
            ;;
        *) /bin/date "$@" ;;
        esac
    }
    log() { :; }
    sleep() { :; }
    charging=false
    [ "$case" = charging ] && charging=true
    on_power() { $charging; }
    # 补丁在布防/休眠失败时会调用它：以 42 退出代表"安全退出看板"
    restore_and_exit() { echo BAILED; exit "$BAIL_RC"; }

    T0=1700000000
    RTC=$WORK/rtc
    DEBUG=false
    WAKE_EXIT_TOLERANCE=$tolerance
    WANT_EXIT=0
    # 先恢复上一用例可能留下的只读状态，再清空，最后应用本用例的限制；
    # 顺序反了的话，对只读文件的重定向失败会直接终止子 shell。
    chmod 755 "$WORK/ps" 2>/dev/null
    chmod 644 "$WORK/rtc" 2>/dev/null
    rm -f "$WORK/ps/power_state"
    : >"$WORK/rtc"
    [ "$case" = rtc-ro ] && chmod 444 "$WORK/rtc"
    [ "$case" = mem-ro ] && chmod 555 "$WORK/ps"

    . "$WORK/rtc_sleep.sh"
    rtc_sleep "$duration"
    echo "WANT_EXIT=$WANT_EXIT"
}

out=$(run_case 900 -1 30)
check "按闹钟准点醒来，不退出" "$out" "WANT_EXIT=0"
out=$(run_case 900 800 30)
check "提前 800 秒醒来，退出" "$out" "WANT_EXIT=1"
out=$(run_case 900 20 30)
check "提前 20 秒醒来（小于容差 30），不退出" "$out" "WANT_EXIT=0"
out=$(run_case 900 800 0)
check "容差设为 0 时关闭该功能" "$out" "WANT_EXIT=0"
out=$(run_case 900 800 30 charging)
check "充电时不尝试休眠（醒着计时）" "$out" "WANT_EXIT=0"
out=$(run_case 900 800 30 rtc-ro); rc=$?
check "闹钟布防失败：安全退出而不是带病等待" "$rc" "$BAIL_RC"
out=$(run_case 900 800 30 mem-ro); rc=$?
check "休眠写入失败：安全退出而不是带病等待" "$rc" "$BAIL_RC"

echo "结果：$pass 项通过，$failed 项失败"
[ "$failed" = 0 ] || exit 1
