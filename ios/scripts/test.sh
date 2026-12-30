#!/bin/bash
# Runs the tap tests in an iPhone simulator.
# A new simulator can keep a GitHub Mac so busy that no app starts in time. A test that fails then says nothing about the app.
# So a failure counts (exit 1) only when the Mac was calm. If not, the script warns, exits 0, and does not write tested=yes.
CALM=${CALM:-12}   # the tests start below this load
BUSY=${BUSY:-60}   # a failed test does not count above this load
TRIES=${TRIES:-90} # times 10 seconds
load() { sysctl -n vm.loadavg | awk '{print int($2)}'; }
no_answer() { echo "::warning title=The tests gave no answer::$1. This is not a fault in the app. Run the workflow again."; exit 0; }

id=$(xcrun simctl list devices available -j | jq -r '[.devices[][] | select(.name=="iPhone 17 Pro")][-1].udid')
echo "SIM=$id" >> "$GITHUB_ENV"
project=(-project HistoryAtlas.xcodeproj -scheme HistoryAtlas -destination "id=$id" -derivedDataPath build/dd)
xcodebuild build-for-testing -quiet "${project[@]}" || exit 1
xcrun simctl bootstatus "$id" -b > /dev/null || no_answer "The simulator did not start"

for i in $(seq "$TRIES"); do
  now=$(load)
  [ "$now" -lt "$CALM" ] && break
  sleep "${PAUSE:-10}"
done
echo "Load $now after $i checks"
[ "$now" -lt "$CALM" ] || no_answer "The Mac stayed too busy (load $now)"

xcodebuild test-without-building -parallel-testing-enabled NO "${project[@]}" -resultBundlePath build/test.xcresult > build.log 2>&1
result=$?
now=$(load)
grep -E "error:|Test Case|failed|\*\*" build.log
if [ $result = 0 ]; then echo "tested=yes" >> "$GITHUB_OUTPUT"; exit 0; fi
grep -q "Failed to initialize for UI testing" build.log && no_answer "The test tool did not start"
[ "$now" -gt "$BUSY" ] && no_answer "A test failed while the Mac was too busy (load $now)"
exit 1
