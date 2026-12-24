#!/bin/bash
# capture.sh PLAN: builds the app, boots a simulator and walks through plans/PLAN.txt. The pictures end in out/.
set -euo pipefail
cd "$(dirname "$0")"
plan=plans/${1:?which plan}.txt
device=${DEVICE:-iPhone 18 Pro}
stage=/tmp/stage
rm -rf $stage out && mkdir -p $stage/shots out
cp "$plan" $stage/plan.txt

udid=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
found = [d["udid"] for r, ds in sorted(json.load(sys.stdin)["devices"].items()) if ".iOS-" in r for d in ds if d["name"] == sys.argv[1]]
print(found[-1])' "$device")
{ sw_vers; xcodebuild -version; xcrun simctl list devices | grep -B99 "$udid" | grep -e '^--' -e "$udid" | tail -2
  system_profiler SPDisplaysDataType; } > out/machine.txt 2>&1 || true

xcrun simctl boot "$udid"
xcodebuild build-for-testing -project Stage.xcodeproj -scheme Stage -destination "id=$udid" -derivedDataPath build \
  COMPILER_INDEX_STORE_ENABLE=NO -quiet
xcrun simctl bootstatus "$udid" >/dev/null

# While a gesture lasts the test cannot take pictures itself, so they are taken from here.
burst() {
  while [ ! -e $stage/done ]; do
    if name=$(cat $stage/burst.txt 2>/dev/null) && [ -n "$name" ]; then
      xcrun simctl io "$udid" screenshot "$stage/shots/$name@$(perl -MTime::HiRes=time -e 'printf "%d", time*1000').png" >/dev/null 2>&1 || true
    else
      sleep 0.05
    fi
  done
}
burst & burst=$!
video=
if grep -q 'do=' "$plan"; then
  xcrun simctl io "$udid" recordVideo --codec=h264 --force out/video.mov >/dev/null 2>&1 & video=$!
fi

status=0
xcodebuild test-without-building -project Stage.xcodeproj -scheme Stage -destination "id=$udid" -derivedDataPath build \
  -only-testing:StageUITests/Capture > out/test.log 2>&1 || status=$?
touch $stage/done
if [ -n "$video" ]; then kill -INT $video; wait $video || true; fi
wait $burst || true
mv $stage/shots/* out/ 2>/dev/null || true
grep -E 'error|failed|passed' out/test.log | tail -20
ls out | wc -l
exit $status
