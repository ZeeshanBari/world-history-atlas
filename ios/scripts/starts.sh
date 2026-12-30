#!/bin/bash
# Starts the app some times in a simulator and prints how long each step of the start takes.
# usage: starts.sh <simulator id> <times>
app=com.zeeshanbari.historyatlas
for i in $(seq "$2"); do
  xcrun simctl terminate "$1" $app 2>/dev/null
  echo "$(date +%T) start $i, load $(sysctl -n vm.loadavg)"
  xcrun simctl launch "$1" $app
  sleep 20
done
xcrun simctl spawn "$1" log show --style compact --last 10m --predicate "subsystem == '$app'"
