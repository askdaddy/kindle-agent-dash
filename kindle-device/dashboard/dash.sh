#!/bin/sh
# Adapted from pascalw/kindle-dash v1.0.0-beta.4 for Kindle PW3 / FW 5.11.1.1.
# Usage: dash.sh        -> daemon loop (stops framework, suspends via RTC)
#        dash.sh once   -> single fetch + draw, no framework stop, no suspend, Wi-Fi left as is
# Project patch on top of kindle-dash-pw3 v0.3.0: a suspend that ends much earlier than the
# RTC alarm (power button, charger plugged in) restores the stock UI and exits the loop.
# See WAKE_EXIT_TOLERANCE. To run while charging, plug the charger in BEFORE starting.
DIR="$(cd "$(dirname "$0")" && pwd)"
DASH_PNG="$DIR/dash.png"
FETCH_DASHBOARD_CMD="$DIR/local/fetch-dashboard.sh"
STOP_FILE="$DIR/STOP"
BATTERY_LOG="$DIR/battery.log"

# set -a: export everything env.sh sets (fetch-dashboard.sh is a child process and needs DASH_URL)
set -a
# shellcheck source=/dev/null  # user config, path only known at runtime
[ -f "$DIR/local/env.sh" ] && . "$DIR/local/env.sh"
set +a

# Trace only after env.sh: its assignments (DASH_TOKEN) must not end up in the log.
DEBUG=${DEBUG:-false}
[ "$DEBUG" = true ] && set -x

INTERVAL_MINUTES=${INTERVAL_MINUTES:-5}
ACTIVE_HOURS=${ACTIVE_HOURS:-*}
minute_field="*/$INTERVAL_MINUTES"
[ "$INTERVAL_MINUTES" -ge 60 ] && minute_field=0
REFRESH_SCHEDULE=${REFRESH_SCHEDULE:-"$minute_field $ACTIVE_HOURS * * *"}
TIMEZONE=${TIMEZONE:-UTC}
FULL_DISPLAY_REFRESH_RATE=${FULL_DISPLAY_REFRESH_RATE:-0}
# A wait longer than one interval means we're outside ACTIVE_HOURS: show sleeping.png instead.
SLEEP_SCREEN_INTERVAL=${SLEEP_SCREEN_INTERVAL:-$((INTERVAL_MINUTES * 60 + 60))}
# fetch-dashboard.sh runs as a child process: export the schedule so it can send it to the server.
export REFRESH_SCHEDULE TIMEZONE SLEEP_SCREEN_INTERVAL
WIFI_TIMEOUT=${WIFI_TIMEOUT:-30}
# Project patch: waking this many seconds (or more) before the RTC alarm is treated as a
# manual wake (power button, USB/charger plugged in) and exits the loop. 0 disables the check.
WAKE_EXIT_TOLERANCE=${WAKE_EXIT_TOLERANCE:-30}
# PW3: /sys/devices/platform/mxc_rtc.0 doesn't exist; max77696 RTC channel 1 (rtc0 left to powerd)
RTC=${RTC:-/sys/class/rtc/rtc1/wakealarm}
GOVERNOR=/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
# flIntensity 0 still leaves the LED at raw 1/4095; only the driver goes to a true 0.
BACKLIGHT=/sys/class/backlight/max77696-bl/brightness

num_refresh=0
WANT_EXIT=0

log() { echo "$(date -u '+%F %T') $*"; }

init() {
  log "Starting dashboard with '$REFRESH_SCHEDULE' ($TIMEZONE) refresh..."

  old_fl=$(lipc-get-prop com.lab126.powerd flIntensity)
  old_gov=$(cat "$GOVERNOR" 2>/dev/null)

  trap restore_and_exit INT TERM HUP

  stop framework
  initctl stop webreader >/dev/null 2>&1
  [ -n "$old_gov" ] && echo powersave >"$GOVERNOR"
  lipc-set-prop com.lab126.powerd preventScreenSaver 1
  lights_off
}

lights_off() {
  lipc-set-prop com.lab126.powerd flIntensity 0
  echo 0 >"$BACKLIGHT"
}

# Undo everything init() did and give the device back to the normal UI.
restore_and_exit() {
  log "Shutting down, restarting framework"
  rm -f "$DIR/dash.pid"
  echo 0 >"$RTC" 2>/dev/null
  [ -n "$old_gov" ] && echo "$old_gov" >"$GOVERNOR"
  lipc-set-prop com.lab126.cmd wirelessEnable 1
  lipc-set-prop com.lab126.powerd preventScreenSaver 0
  [ -n "$old_fl" ] && lipc-set-prop com.lab126.powerd flIntensity "$old_fl"
  # Project patch: sweep the crash collections that stopping the framework leaves in
  # documents/, so the restarted library indexer never sees them (they made cvm crash-loop
  # on 2026-12-01). dmcc names them two ways: app-prefixed (cvm_*, KPPMainAppV2_*) or
  # date-first (Dec_01_...). DISABLE_CORE_DUMP stops most of it, not this part.
  rm -f "$DIR/../documents/"cvm_*crash* "$DIR/../documents/"KPPMainAppV2_*crash* \
    "$DIR/../documents/"[A-Z][a-z][a-z]_[0-9][0-9]_* 2>/dev/null
  start framework
  exit 0
}

# Charging or on USB: stay awake (sleep instead of suspend). See notes: isCharging reads 0 at 100% on USB.
on_power() {
  [ "$(lipc-get-prop com.lab126.powerd isCharging)" = 1 ] && return 0
  lipc-get-prop com.lab126.powerd battStateInfo | grep -q '"usb":true'
}

wifi_on() {
  lipc-set-prop com.lab126.cmd wirelessEnable 1
  i=0
  while [ "$(lipc-get-prop com.lab126.wifid cmState)" != CONNECTED ]; do
    [ "$i" -ge "$WIFI_TIMEOUT" ] && log "Couldn't connect to Wi-Fi" && return 1
    i=$((i + 1))
    sleep 1
  done
}

wifi_off() {
  lipc-set-prop com.lab126.cmd wirelessEnable 0
}

prepare_sleep() {
  log "Preparing sleep"
  /usr/sbin/eips -f -g "$DIR/sleeping.png"
  # Give screen time to refresh
  sleep 2
  # Ensure a full screen refresh is triggered after wake from sleep
  num_refresh=$FULL_DISPLAY_REFRESH_RATE
}

# Wi-Fi on, fetch, draw. Wi-Fi is left on: the caller turns it off after the abort window.
refresh_dashboard() {
  log "Refreshing dashboard"
  wifi_t0=$(date +%s)
  fetch_status=1
  if wifi_on; then
    "$FETCH_DASHBOARD_CMD" "$DASH_PNG.tmp"
    fetch_status=$?
  fi

  if [ "$fetch_status" -ne 0 ]; then
    log "Not updating screen, fetch-dashboard returned $fetch_status"
    return 1
  fi
  mv "$DASH_PNG.tmp" "$DASH_PNG"

  if [ "$num_refresh" -eq "$FULL_DISPLAY_REFRESH_RATE" ]; then
    num_refresh=0
    log "Full screen refresh"
    /usr/sbin/eips -f -g "$DASH_PNG"
  else
    log "Partial screen refresh"
    /usr/sbin/eips -g "$DASH_PNG"
  fi

  num_refresh=$((num_refresh + 1))
}

# One line per refresh in battery.log: timestamp, battery %, fetch result, seconds Wi-Fi was on.
log_cycle() {
  result=ok
  [ "$fetch_status" -ne 0 ] && result="fail($fetch_status)"
  echo "$(date -u '+%FT%TZ') batt=$(gasgauge-info -s) fetch=$result wifi_s=$(($(date +%s) - wifi_t0))" >>"$BATTERY_LOG"
}

# Seconds until the next scheduled refresh. Falls back to 300 on garbage: an arithmetic error
# would kill the loop with the framework stopped.
next_wakeup() {
  s=$("$DIR/next-wakeup" --schedule="$REFRESH_SCHEDULE" --timezone="$TIMEZONE")
  case $s in
  '' | *[!0-9]*)
    echo "next-wakeup returned '$s', using 300s" >&2
    s=300
    ;;
  esac
  echo "$s"
}

rtc_sleep() {
  duration=$1

  # < 15s: the alarm could already be in the past when "mem" lands, and never fire.
  # Project patch (revised 2026-12-01): never suspend while charging. The first "mem" write
  # on a charger failed ("Suspend failed") and the device spontaneously rebooted minutes
  # later; on a charger, plain sleep is safe and the loop keeps refreshing on schedule.
  if [ "$DEBUG" = true ] || [ "$duration" -lt 15 ] || on_power; then
    log "Sleeping ${duration}s instead of suspending (on power, short interval or DEBUG)"
    sleep "$duration"
    return
  fi

  # wakealarm takes an absolute epoch, reads empty when unset, and is EBUSY if already set.
  # Project patch: something else occasionally holds rtc1 armed; our write then fails with
  # EBUSY, and checking "non-empty" let us suspend under a FOREIGN alarm that fired seconds
  # later and read as a manual wake. Require our own value to read back before suspending.
  alarm_at=$(($(date +%s) + duration))
  tries=0
  while [ "$tries" -lt 3 ]; do
    echo 0 2>/dev/null >"$RTC"
    echo "$alarm_at" 2>/dev/null >"$RTC"
    [ "$(cat "$RTC" 2>/dev/null)" = "$alarm_at" ] && break
    tries=$((tries + 1))
    sleep 1
  done
  # Project patch: a failed suspend leaves the system in a state that ended in a spontaneous
  # reboot once (2026-12-01, on a charger). Bail out cleanly instead of sleeping in it.
  if [ "$(cat "$RTC" 2>/dev/null)" != "$alarm_at" ]; then
    log "Couldn't arm our own RTC alarm, restoring the stock UI and exiting"
    restore_and_exit
  fi
  if ! echo mem 2>/dev/null >/sys/power/state; then
    log "Suspend failed, restoring the stock UI and exiting"
    restore_and_exit
  fi

  # Project patch: coming back from "mem" well before the alarm means something else woke us
  # (power button, charger plugged in): give the UI back instead of starting another cycle.
  woke_early=$((alarm_at - $(date +%s)))
  if [ "$WAKE_EXIT_TOLERANCE" -gt 0 ] && [ "$woke_early" -gt "$WAKE_EXIT_TOLERANCE" ]; then
    log "Woken ${woke_early}s before the alarm, exiting on manual wake"
    WANT_EXIT=1
  fi
}

main_loop() {
  while true; do
    if [ -f "$STOP_FILE" ]; then
      log "STOP file found"
      restore_and_exit
    fi

    # powerd may re-apply its own level on resume
    lights_off
    log "Battery level: $(gasgauge-info -s)%."

    refreshed=false
    if [ "$(next_wakeup)" -gt "$SLEEP_SCREEN_INTERVAL" ]; then
      action="sleep"
      prepare_sleep
    else
      action="suspend"
      refresh_dashboard
      refreshed=true
    fi

    # Abort window, Wi-Fi still on so STOP can be created over SSH.
    sleep 10
    [ -f "$STOP_FILE" ] && continue

    # Project patch: Wi-Fi always goes off before suspend, so network traffic can't wake the
    # device and read as a manual wake. It comes back at the next refresh anyway.
    wifi_off
    [ "$refreshed" = true ] && log_cycle

    # Project patch: same sweep every cycle — crash collections keep landing in documents/
    # while the framework is stopped, and the indexer chokes on them.
    rm -f "$DIR/../documents/"cvm_*crash* "$DIR/../documents/"KPPMainAppV2_*crash* \
      "$DIR/../documents/"[A-Z][a-z][a-z]_[0-9][0-9]_* 2>/dev/null

    # recompute: fetch + the 10s pause ate into the interval
    next_wakeup_secs=$(next_wakeup)
    log "Going to $action, next wakeup in ${next_wakeup_secs}s"

    rtc_sleep "$next_wakeup_secs"

    # Project patch: a suspend that ended early without a charger = power button: exit.
    if [ "$WANT_EXIT" = 1 ]; then
      restore_and_exit
    fi
  done
}

if [ "$1" = once ]; then
  num_refresh=$FULL_DISPLAY_REFRESH_RATE
  refresh_dashboard
  log_cycle
  exit "$fetch_status"
fi

# Project patch: give the scriptlet launcher app a moment to exit cleanly before init()
# stops the framework — otherwise appmgrd flags it as failed and pops an error dialog
# right before the dashboard appears.
sleep 3

init
main_loop
