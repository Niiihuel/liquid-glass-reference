#!/bin/bash
# capture.sh PLAN: builds the app, boots a simulator and walks through plans/PLAN.txt. The pictures end in out/.
set -euo pipefail
cd "$(dirname "$0")"
plan=plans/${1:?which plan}.txt
stage=/tmp/stage
rm -rf $stage out && mkdir -p $stage out && ln -s "$PWD/out" $stage/shots
say() { echo "$(date +%T) load$(sysctl -n vm.loadavg | tr -d '{}')| $*" | tee -a out/run.log; }

udid=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
# The start of a name is enough: "iPad Pro 13-inch".
found = [(len(d["name"]), d["udid"]) for r, ds in json.load(sys.stdin)["devices"].items() if r.endswith(sys.argv[2]) for d in ds if d["name"].startswith(sys.argv[1])]
print(min(found)[1])' "${DEVICE:-iPhone 18 Pro}" "${RUNTIME:-iOS-27-2}")
{ sw_vers; xcodebuild -version; echo "${DEVICE:-iPhone 18 Pro} ${RUNTIME:-iOS-27-2}"; } > out/machine.txt

# A booted simulator overloads this machine, so the build comes first (actions/runner-images#15553).
xcodebuild build-for-testing -project Stage.xcodeproj -scheme Stage -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build ARCHS=arm64 COMPILER_INDEX_STORE_ENABLE=NO -quiet
say built
sudo mdutil -a -i off >/dev/null 2>&1 || true
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" >/dev/null
xcrun simctl install "$udid" build/Build/Products/Debug-iphonesimulator/Stage.app
xcrun simctl launch "$udid" reference.stage >/dev/null
say booted
ps -Aro %cpu,comm | sed -n 1,16p > out/busy.txt # Not head: it would break the pipe, and pipefail the script.

show() {
  printf '%s' "$1" > $stage/scene.new && mv $stage/scene.new $stage/scene.txt
  for _ in $(seq 600); do
    [ "$(cat $stage/ready.txt 2>/dev/null)" = "$1" ] && return
    sleep 0.1
  done
  say "never shown: $1"; return 1
}

# Two equal pictures in a row: nothing moves any more. A spinner never stops, and its last picture is as good.
still() {
  rm -f $stage/last.png
  for _ in $(seq 15); do
    xcrun simctl io "$udid" screenshot "out/$1.png" >/dev/null 2>&1
    if cmp -s "out/$1.png" $stage/last.png; then say "$1"; return; fi
    cp "out/$1.png" $stage/last.png
    sleep 0.3
  done
  say "never still: $1"
}

status=0
while IFS= read -r line; do
  name=${line#name=}; name=${name%%;*}
  { show "$line" && still "$name"; } || status=1
done < <(grep '^name=' "$plan" | grep -v 'do=')

# Gestures and frames of the elements need a UI test. While a gesture lasts the test cannot take pictures itself,
# so they are taken from here.
if grep -E '^name=.*;(do=|tree)' "$plan" > $stage/plan.txt; then
  burst() {
    while [ ! -e $stage/done ]; do
      if name=$(cat $stage/burst.txt 2>/dev/null) && [ -n "$name" ]; then
        at=$(perl -MTime::HiRes=time -e 'printf "%d", time*1000')
        xcrun simctl io "$udid" screenshot "out/$name@$at.png" >/dev/null 2>&1 || true
      else
        sleep 0.05
      fi
    done
  }
  burst & burst=$!
  xcrun simctl io "$udid" recordVideo --codec=h264 --force out/video.mov >/dev/null 2>&1 & video=$!
  xcodebuild test-without-building -project Stage.xcodeproj -scheme Stage -destination "id=$udid" \
    -derivedDataPath build -only-testing:StageUITests/Capture > out/test.log 2>&1 || status=1
  touch $stage/done
  kill -INT $video; wait $video $burst || true
  grep -E 'error|failed|passed' out/test.log | tail -8
  say tested
fi
ls out
exit $status
