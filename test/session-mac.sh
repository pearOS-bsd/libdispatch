#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# session-mac.sh DYLIB: ONLY on a throwaway macOS VM (SIP off, disk changes discarded).  Makes every program the login session starts from now on use DYLIB
# as its libdispatch (launchctl setenv DYLD_LIBRARY_PATH), restarts the Finder, the Dock and the menu bar, opens some of Apple's applications, and reports
# for each process which libdispatch is mapped, whether it is still alive and whether anything crashed.  Undone at the end (launchctl unsetenv).
LIB=$1; d=$(dirname $LIB)/lib; mkdir -p $d; cp $LIB $d/libdispatch.dylib; codesign -f -s - $d/libdispatch.dylib || exit 1
s() { echo pear | sudo -S -p "" "$@"; }
console=$(stat -f %Su /dev/console); echo "console user: $console"
ls ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports 2>/dev/null | grep ips | sort > /tmp/pear-wf/crash.before
# the variable has to be set in the login session's launchd domain (not the ssh one)
gui() { s launchctl asuser $(id -u) sudo -u $(id -un) "$@"; }
# APPLE=1: the control run, the same override with Apple's own second build of the library (to tell what is ours from what an override does by itself)
[ -z "$APPLE" ] || d=/usr/lib/system/introspection
gui launchctl setenv DYLD_LIBRARY_PATH $d; echo "session DYLD_LIBRARY_PATH: $(gui launchctl getenv DYLD_LIBRARY_PATH)"
killall Finder Dock SystemUIServer ControlCenter NotificationCenter cfprefsd 2>/dev/null; sleep 5
for a in TextEdit Calculator Preview "System Settings" Safari Terminal; do gui open -a "$a" 2>&1; sleep 4; done
sleep 30
rc=0
for n in Finder Dock SystemUIServer ControlCenter NotificationCenter TextEdit Calculator Preview "System Settings" Safari Terminal; do
	p=$(pgrep -x "$n" | head -1)
	[ -n "$p" ] || { echo "$n: NOT RUNNING"; rc=1; continue; }
	m=$(s vmmap $p 2>/dev/null | grep -m1 -o '/[^ ]*libdispatch.dylib')
	echo "$n: pid $p, libdispatch ${m:-unknown}, up $(ps -o etime= -p $p | tr -d ' ')"
done
echo "processes of the machine with ours mapped: $(s lsof 2>/dev/null | grep "$d/libdispatch.dylib" | awk '{print $1}' | sort -u | tr '\n' ' ')"
ls ~/Library/Logs/DiagnosticReports /Library/Logs/DiagnosticReports 2>/dev/null | grep ips | sort > /tmp/pear-wf/crash.after
echo "new crash reports:"; comm -13 /tmp/pear-wf/crash.before /tmp/pear-wf/crash.after
mkdir -p /tmp/pear-wf/crashes
for f in $(comm -13 /tmp/pear-wf/crash.before /tmp/pear-wf/crash.after); do s cat ~/Library/Logs/DiagnosticReports/$f /Library/Logs/DiagnosticReports/$f 2>/dev/null > /tmp/pear-wf/crashes/$f; done
gui screencapture -x /tmp/pear-wf/shot.png 2>&1
gui launchctl unsetenv DYLD_LIBRARY_PATH
exit $rc
