#!/bin/sh
# Start dash.sh fully detached: own session, no inherited fds (the scriptlet launcher
# pipes our stdout to fbink and would otherwise wait on it), own log.
DIR=/mnt/us/dashboard
mkdir -p "$DIR/logs"
# pid file, not pgrep -f: over SSH, pgrep -f also matches the remote shell whose cmdline contains the pattern.
# Project patch: after an unclean stop (force reboot, USB unmount) the pid file goes stale,
# and once the pid got recycled by another process this check refused to start with
# "dash.sh already running". Also require the pid to actually belong to dash.sh.
pid=$(cat "$DIR/dash.pid" 2>/dev/null)
if [ -n "$pid" ] && [ -d "/proc/$pid" ] && tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | grep -q "dash.sh"; then
  echo "dash.sh already running"
  exit 1
fi
rm -f "$DIR/STOP"
setsid nohup sh "$DIR/dash.sh" </dev/null >>"$DIR/logs/dash.log" 2>&1 &
echo $! >"$DIR/dash.pid"
